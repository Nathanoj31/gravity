@testable import DataTransfer
import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct BackupTests {
    private let start = Date(timeIntervalSince1970: 1_750_000_000)

    @Test func roundTripKeepsAllDataAndRelationships() throws {
        let source = try GravityModelContainer.make(.inMemory)
        try SampleData.fill(source.mainContext, start: start)
        let original = try GravityBackup.snapshot(of: source.mainContext, createdAt: start, appVersion: "1.0 (1)")

        let encoded = try original.encoded()
        let decoded = try GravityBackup.decode(encoded)
        #expect(decoded.setEntries.count == 2)
        #expect(decoded.exercises.count == original.exercises.count)
        // Einlesen und erneutes Schreiben ist verlustfrei (Datumswerte auf Millisekunden gerundet).
        #expect(try decoded.encoded() == encoded)

        let target = try GravityModelContainer.make(.inMemory)
        try decoded.restore(into: target.mainContext)
        let restored = try GravityBackup.snapshot(of: target.mainContext, createdAt: start, appVersion: "1.0 (1)")
        #expect(restored.normalized == decoded.normalized)

        let workout = try #require(try target.mainContext.fetch(FetchDescriptor<Workout>()).first)
        let entry = try #require(workout.orderedExercises.first)
        #expect(entry.exercise?.name == "Bankdrücken")
        #expect(entry.variant?.name == "Hammer Strength")
        #expect(entry.sets?.count == 2)
        #expect(workout.planDay?.plan?.name == "Push/Pull")
    }

    @Test func goalsTravelWithTheBackup() throws {
        let suite = "gravity.tests.goals.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let goal = TrainingGoal(exerciseID: UUID(), exerciseName: "Bankdrücken", metric: .load(reps: 1), target: 100, createdAt: start)
        defaults.set(TrainingGoals([goal]).rawValue, forKey: TrainingGoals.storageKey)

        let container = try GravityModelContainer.make(.inMemory)
        let backup = try GravityBackup.snapshot(of: container.mainContext, createdAt: start, appVersion: "1.0 (1)", defaults: defaults)
        let decoded = try GravityBackup.decode(try backup.encoded())
        #expect(decoded.goals == [goal])

        // Ältere Backups ohne Ziele lassen die Liste weg; dann bleiben vorhandene Ziele unangetastet.
        var old = backup
        old.goals = nil
        #expect(try GravityBackup.decode(try old.encoded()).goals == nil)
    }

    @Test func restoreReplacesExistingData() throws {
        let container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        context.insert(Exercise(name: "Alt"))
        context.insert(BodyMeasurement(kind: .bodyWeight, value: 90, date: start))
        try context.save()

        var backup = GravityBackup(createdAt: start, appVersion: "1.0")
        backup.exercises = [ExerciseRecord(Exercise(name: "Neu"))]
        try backup.restore(into: context)

        let names = try context.fetch(FetchDescriptor<Exercise>()).map(\.name)
        #expect(names == ["Neu"])
        #expect(try context.fetchCount(FetchDescriptor<BodyMeasurement>()) == 0)
    }

    @Test func rejectsForeignAndNewerFiles() throws {
        #expect(throws: BackupError.notABackup) {
            try GravityBackup.decode(Data(#"{"hello":"world"}"#.utf8))
        }
        #expect(throws: BackupError.notABackup) {
            try GravityBackup.decode(Data("kein json".utf8))
        }
        #expect(throws: BackupError.newerVersion(99)) {
            try GravityBackup.decode(Data(#"{"format":"gravity-backup","formatVersion":99}"#.utf8))
        }
    }

    @Test func datesKeepMillisecondsAndReadPlainISO() throws {
        let date = Date(timeIntervalSince1970: 1_764_756_605.1204)
        let text = BackupDateCoding.string(from: date)
        #expect(text == "2025-12-03T10:10:05.120Z")
        #expect(try BackupDateCoding.date(from: text) == Date(timeIntervalSince1970: 1_764_756_605.12))
        #expect(try BackupDateCoding.date(from: "2025-12-03T10:10:05Z") == Date(timeIntervalSince1970: 1_764_756_605))
    }

    @Test func missingOptionalFieldsAndListsStillDecode() throws {
        let json = #"""
        {"format":"gravity-backup","formatVersion":1,"createdAt":"2026-12-03T10:00:00Z","appVersion":"1.0",
         "exercises":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Dips","kind":"bodyweight",
           "equipment":"bodyweight","isUnilateral":false,"isFavorite":false,"isArchived":false,
           "isBuiltIn":false,"createdAt":"2026-12-01T10:00:00Z"}]}
        """#
        let backup = try GravityBackup.decode(Data(json.utf8))
        #expect(backup.exercises.first?.name == "Dips")
        #expect(backup.workouts.isEmpty)
    }
}

extension GravityBackup {
    /// Gleiche Reihenfolge für den Vergleich; SwiftData liefert Objekte ungeordnet.
    var normalized: GravityBackup {
        var copy = self
        copy.exercises.sort { $0.id.uuidString < $1.id.uuidString }
        copy.exerciseVariants.sort { $0.id.uuidString < $1.id.uuidString }
        copy.muscleTargets.sort { $0.id.uuidString < $1.id.uuidString }
        copy.exerciseNotes.sort { $0.id.uuidString < $1.id.uuidString }
        copy.exerciseAlternatives.sort { $0.id.uuidString < $1.id.uuidString }
        copy.plans.sort { $0.id.uuidString < $1.id.uuidString }
        copy.planDays.sort { $0.id.uuidString < $1.id.uuidString }
        copy.planExercises.sort { $0.id.uuidString < $1.id.uuidString }
        copy.plannedSets.sort { $0.id.uuidString < $1.id.uuidString }
        copy.mesocycles.sort { $0.id.uuidString < $1.id.uuidString }
        copy.mesocycleWeeks.sort { $0.id.uuidString < $1.id.uuidString }
        copy.workoutTemplates.sort { $0.id.uuidString < $1.id.uuidString }
        copy.workouts.sort { $0.id.uuidString < $1.id.uuidString }
        copy.workoutExercises.sort { $0.id.uuidString < $1.id.uuidString }
        copy.setEntries.sort { $0.id.uuidString < $1.id.uuidString }
        copy.bodyMeasurements.sort { $0.id.uuidString < $1.id.uuidString }
        copy.painNotes.sort { $0.id.uuidString < $1.id.uuidString }
        copy.plateInventory.sort { $0.id.uuidString < $1.id.uuidString }
        copy.barProfiles.sort { $0.id.uuidString < $1.id.uuidString }
        copy.importRecords.sort { $0.id.uuidString < $1.id.uuidString }
        return copy
    }
}

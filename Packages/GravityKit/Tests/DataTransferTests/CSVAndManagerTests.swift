@testable import DataTransfer
import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct CSVExportTests {
    @Test func tableUsesSemicolonsDecimalCommaAndQuotes() throws {
        var table = CSVTable(header: ["Übung", "Gewicht (kg)"])
        table.append(["Bank; schräg", CSVField.number(82.5)])
        table.append(["Sitz \"4\"", CSVField.number(nil as Double?)])
        let data = table.data
        // UTF-8-BOM, damit Excel die Umlaute erkennt.
        #expect(Array(data.prefix(3)) == [0xEF, 0xBB, 0xBF])
        let text = try #require(String(data: data.dropFirst(3), encoding: .utf8))
        #expect(text == "Übung;Gewicht (kg)\r\n\"Bank; schräg\";82,5\r\n\"Sitz \"\"4\"\"\";\r\n")
    }

    @Test func setsContainOnlyCompletedSetsOfFinishedWorkouts() throws {
        let container = try GravityModelContainer.make(.inMemory)
        let start = Date(timeIntervalSince1970: 1_750_000_000)
        try SampleData.fill(container.mainContext, start: start)
        let running = Workout(startedAt: start)
        container.mainContext.insert(running)

        let table = try CSVExport.sets(in: container.mainContext)
        #expect(table.rows.count == 2)
        #expect(table.rows.last?[3] == "Bankdrücken")
        #expect(table.rows.last?[9] == "82,5")
        #expect(table.rows.first?[6] == SetType.warmup.displayName)
    }
}

@MainActor
struct FileBackupManagerTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-tests-\(UUID().uuidString)")
    private let defaults = UserDefaults(suiteName: "gravity-tests-\(UUID().uuidString)")!
    private let container: ModelContainer

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        try SampleData.fill(container.mainContext, start: Date(timeIntervalSince1970: 1_750_000_000))
    }

    private func makeManager(now: @escaping @MainActor () -> Date = { .now }, isWorkoutActive: Bool = false) -> FileBackupManager {
        FileBackupManager(
            context: container.mainContext,
            appVersion: "Test",
            directory: directory,
            defaults: defaults,
            isWorkoutActive: { isWorkoutActive },
            now: now
        )
    }

    private func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path()).sorted()
    }

    @Test func automaticBackupRunsDailyAndKeepsTheNewest() async throws {
        let clock = Clock(date: Date(timeIntervalSince1970: 1_764_756_000))
        let manager = makeManager(now: { clock.date })

        await manager.runAutomaticBackupIfDue()
        await manager.runAutomaticBackupIfDue()
        #expect(try files().count == 1)

        for _ in 0..<20 {
            clock.date += FileBackupManager.automaticInterval
            await manager.runAutomaticBackupIfDue()
        }
        #expect(try files().count == FileBackupManager.keptAutomaticBackups)
        #expect(manager.lastAutomaticBackup == clock.date)
    }

    @Test func automaticBackupIsCopiedToTheChosenFolder() async throws {
        let external = FileManager.default.temporaryDirectory.appending(path: "gravity-extern-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: external, withIntermediateDirectories: true)
        let clock = Clock(date: Date(timeIntervalSince1970: 1_764_756_000))
        let manager = makeManager(now: { clock.date })

        try await manager.chooseExternalFolder(external)
        #expect(manager.externalFolderName == external.lastPathComponent)
        #expect(try FileManager.default.contentsOfDirectory(atPath: external.path()).count == 1)

        clock.date += 60
        await manager.runAutomaticBackupIfDue()
        let copies = try FileManager.default.contentsOfDirectory(atPath: external.path())
        #expect(copies.count == 2)
        #expect(copies.allSatisfy { name in name.hasPrefix("Gravity-Auto-") })
        // Ein neuer Manager findet den Ordner über das Lesezeichen wieder.
        #expect(makeManager().externalFolderName == external.lastPathComponent)

        manager.removeExternalFolder()
        #expect(makeManager().externalFolderName == nil)
    }

    @Test func automaticBackupCanBeSwitchedOff() async throws {
        let manager = makeManager()
        manager.isAutomaticBackupEnabled = false
        await manager.runAutomaticBackupIfDue()
        #expect(!FileManager.default.fileExists(atPath: directory.path()))
        #expect(makeManager().isAutomaticBackupEnabled == false)
    }

    @Test func restoreKeepsASafetyCopyAndIsBlockedDuringWorkout() async throws {
        let backup = try await makeManager().makeBackup()
        #expect(backup.kind == .json)

        await #expect(throws: BackupError.workoutRunning) {
            try await makeManager(isWorkoutActive: true).restore(backup.data)
        }

        let summary = try await makeManager().restore(backup.data)
        #expect(summary.workoutCount == 1)
        #expect(summary.setCount == 2)
        #expect(try files().contains { $0.hasPrefix("Vor-Wiederherstellung-") })
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SetEntry>()) == 2)
    }

    @Test func resetDeletesTrainingDataButKeepsPlansAndExercises() async throws {
        let context = container.mainContext
        let exercises = try context.fetchCount(FetchDescriptor<Exercise>())
        let plans = try context.fetchCount(FetchDescriptor<Plan>())
        let goal = TrainingGoal(exerciseID: UUID(), exerciseName: "Bankdrücken", metric: .load(reps: 1), target: 100, achievedAt: .now)
        defaults.set(TrainingGoals([goal]).rawValue, forKey: TrainingGoals.storageKey)

        await #expect(throws: BackupError.workoutRunning) {
            try await makeManager(isWorkoutActive: true).resetTrainingData()
        }

        let summary = try await makeManager().resetTrainingData()
        #expect(summary.workoutCount == 1)
        #expect(summary.setCount == 2)
        #expect(try files().contains { $0.hasPrefix("Vor-Testdaten-Loeschen-") })
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<BodyMeasurement>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == exercises)
        #expect(try context.fetchCount(FetchDescriptor<Plan>()) == plans)
        let reopened = try #require(defaults.string(forKey: TrainingGoals.storageKey).flatMap(TrainingGoals.init(rawValue:)))
        #expect(reopened.items.count == 1)
        #expect(reopened.items.first?.isAchieved == false)
    }

    @Test func resetEverythingEmptiesDatabaseAndSettingsButKeepsBackupSetup() async throws {
        let context = container.mainContext
        defaults.set(true, forKey: "onboarding.completed")
        let manager = makeManager()
        manager.isAutomaticBackupEnabled = false

        try await manager.resetEverything()

        #expect(try files().contains { $0.hasPrefix("Vor-Komplett-Reset-") })
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Plan>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<BodyMeasurement>()) == 0)
        #expect(defaults.object(forKey: "onboarding.completed") == nil)
        #expect(makeManager().isAutomaticBackupEnabled == false)
    }

    @Test func csvExportHasSetsAndBody() throws {
        let files = try makeManager().makeCSVExport()
        #expect(files.map(\.kind) == [.csv, .csv])
        #expect(files.allSatisfy { !$0.data.isEmpty })
    }
}

@MainActor
private final class Clock {
    var date: Date

    init(date: Date) {
        self.date = date
    }
}

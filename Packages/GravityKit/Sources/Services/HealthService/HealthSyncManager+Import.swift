import Domain
import Foundation
import Persistence
import SwiftData

/// Ergebnis eines Imports aus Apple Health.
public struct HealthImportResult: Equatable, Sendable {
    public var workouts = 0
    public var bodyWeights = 0
    public var skipped = 0
    /// Trainings, die zeitgleich zu einem Gravity-Training liefen (z. B. „Krafttraining“ auf der Watch) und
    /// darum nicht übernommen wurden, plus früher übernommene Doppelte, die jetzt entfernt wurden (F2).
    public var duplicates = 0

    public init(workouts: Int = 0, bodyWeights: Int = 0, skipped: Int = 0, duplicates: Int = 0) {
        self.workouts = workouts
        self.bodyWeights = bodyWeights
        self.skipped = skipped
        self.duplicates = duplicates
    }
}

/// Import vergangener Trainings und Körpergewichte aus Apple Health (DA-06, DA-07).
///
/// Wiederholbar ohne Duplikate: Jedes übernommene Objekt merkt sich seine Health-ID. Was Gravity selbst
/// geschrieben hat, wird übersprungen. Cardio-Trainings werden zu einer Cardio-Übung mit einem Satz
/// (Dauer, Strecke); andere Trainings erscheinen ohne Übungen im Verlauf und im Kalender.
///
/// Doppelte (F2): Läuft ein Health-Training zeitgleich zu einem in Gravity geloggten Training, ist es dasselbe
/// Training, nur zusätzlich auf der Watch aufgezeichnet. Es wird nicht übernommen. Ausnahme: Cardio aus Health
/// bleibt, wenn das Gravity-Training selbst kein Cardio enthält (z. B. Laufband auf der Watch, Kraft in Gravity).
public extension HealthSyncManager {
    func importHistory(since start: Date) async throws -> HealthImportResult {
        try await store.requestAuthorization()
        var result = HealthImportResult()
        let logged = try loggedWorkouts()
        result.duplicates += try removeImportedDuplicates(of: logged)

        let workouts = try await store.workouts(since: start)
        for sample in workouts where !sample.isFromGravity {
            if try workout(healthKitID: sample.healthID) != nil {
                result.skipped += 1
                continue
            }
            if Self.duplicates(sample, logged: logged) {
                result.duplicates += 1
                continue
            }
            try insert(sample)
            result.workouts += 1
        }

        let weights = try await store.samples(of: .bodyMass, since: start)
        for sample in weights where !sample.isFromGravity {
            if try measurements.measurement(healthKitID: sample.healthID) != nil
                || measurements.hasDuplicate(of: .bodyWeight, value: sample.value, at: sample.date) {
                result.skipped += 1
                continue
            }
            try measurements.add(.bodyWeight, value: sample.value, at: sample.date, customName: nil, healthKitID: sample.healthID)
            result.bodyWeights += 1
        }
        try context.save()
        return result
    }

    /// Ob das Health-Training dasselbe ist wie ein in Gravity geloggtes (zeitliche Überschneidung).
    internal static func duplicates(_ sample: HealthWorkoutSample, logged: [LoggedInterval]) -> Bool {
        logged.contains { own in
            own.overlaps(start: sample.start, end: sample.end) && (!sample.isCardio || own.hasCardio)
        }
    }

    /// Zeitraum eines in Gravity geloggten (nicht importierten) Trainings.
    internal struct LoggedInterval {
        var start: Date
        var end: Date
        var hasCardio: Bool

        func overlaps(start other: Date, end otherEnd: Date) -> Bool {
            start < otherEnd && other < end
        }
    }

    private func loggedWorkouts() throws -> [LoggedInterval] {
        let imported = WorkoutSource.imported.rawValue
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.endedAt != nil && $0.sourceRaw != imported }
        )
        return try context.fetch(descriptor).compactMap { workout in
            guard let end = workout.endedAt else { return nil }
            let hasCardio = workout.orderedExercises.contains { $0.exercise?.kind == .cardio }
            return LoggedInterval(start: workout.startedAt, end: end, hasCardio: hasCardio)
        }
    }

    /// Entfernt früher übernommene Trainings ohne Übungen (z. B. „Krafttraining“ der Watch), die zeitgleich
    /// zu einem Gravity-Training liefen. Sie tragen keine eigenen Daten, nur Start und Ende.
    private func removeImportedDuplicates(of logged: [LoggedInterval]) throws -> Int {
        guard !logged.isEmpty else { return 0 }
        let imported = WorkoutSource.imported.rawValue
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.sourceRaw == imported })
        var removed = 0
        for workout in try context.fetch(descriptor) where workout.orderedExercises.isEmpty {
            let end = workout.endedAt ?? workout.startedAt
            guard logged.contains(where: { $0.overlaps(start: workout.startedAt, end: end) }) else { continue }
            context.delete(workout)
            removed += 1
        }
        return removed
    }

    private func workout(healthKitID: String) throws -> Workout? {
        var descriptor = FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.healthKitID == healthKitID })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func insert(_ sample: HealthWorkoutSample) throws {
        let workout = Workout(startedAt: sample.start, source: .imported)
        workout.endedAt = max(sample.end, sample.start)
        workout.title = sample.activityName
        workout.healthKitID = sample.healthID
        context.insert(workout)

        guard sample.isCardio else { return }
        let entry = WorkoutExercise(order: 0)
        context.insert(entry)
        entry.exercise = try cardioExercise(named: sample.activityName)
        workout.exercises = [entry]

        let set = SetEntry(order: 0)
        context.insert(set)
        set.durationSeconds = sample.end.timeIntervalSince(sample.start)
        set.distanceMeters = sample.distanceMeters
        set.completedAt = sample.end
        entry.sets = [set]
    }

    /// Vorhandene Cardio-Übung gleichen Namens oder eine neue.
    private func cardioExercise(named name: String) throws -> Exercise {
        let cardio = ExerciseKind.cardio.rawValue
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate<Exercise> { $0.name == name && $0.kindRaw == cardio })
        descriptor.fetchLimit = 1
        if let existing = try context.fetch(descriptor).first { return existing }
        let exercise = Exercise(name: name, kind: .cardio, equipment: .other)
        context.insert(exercise)
        return exercise
    }
}

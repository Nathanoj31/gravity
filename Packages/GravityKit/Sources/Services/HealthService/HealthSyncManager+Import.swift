import Domain
import Foundation
import Persistence
import SwiftData

/// Ergebnis eines Imports aus Apple Health.
public struct HealthImportResult: Equatable, Sendable {
    public var workouts = 0
    public var bodyWeights = 0
    public var skipped = 0

    public init(workouts: Int = 0, bodyWeights: Int = 0, skipped: Int = 0) {
        self.workouts = workouts
        self.bodyWeights = bodyWeights
        self.skipped = skipped
    }
}

/// Import vergangener Trainings und Körpergewichte aus Apple Health (DA-06, DA-07).
///
/// Wiederholbar ohne Duplikate: Jedes übernommene Objekt merkt sich seine Health-ID. Was Gravity selbst
/// geschrieben hat, wird übersprungen. Cardio-Trainings werden zu einer Cardio-Übung mit einem Satz
/// (Dauer, Strecke); andere Trainings erscheinen ohne Übungen im Verlauf und im Kalender.
public extension HealthSyncManager {
    func importHistory(since start: Date) async throws -> HealthImportResult {
        try await store.requestAuthorization()
        var result = HealthImportResult()

        let workouts = try await store.workouts(since: start)
        for sample in workouts where !sample.isFromGravity {
            if try workout(healthKitID: sample.healthID) != nil {
                result.skipped += 1
                continue
            }
            try insert(sample)
            result.workouts += 1
        }

        let weights = try await store.samples(of: .bodyMass, since: start)
        for sample in weights where !sample.isFromGravity {
            if try measurements.measurement(healthKitID: sample.healthID) != nil {
                result.skipped += 1
                continue
            }
            try measurements.add(.bodyWeight, value: sample.value, at: sample.date, customName: nil, healthKitID: sample.healthID)
            result.bodyWeights += 1
        }
        try context.save()
        return result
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

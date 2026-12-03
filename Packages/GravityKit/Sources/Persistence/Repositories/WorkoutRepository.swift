import Domain
import Foundation
import SwiftData

/// Lesen und Schreiben von Trainings. Jede Änderung wird sofort gespeichert (NF-02).
@MainActor
public protocol WorkoutRepository: AnyObject {
    /// Das laufende Training, falls eines existiert (für die Wiederaufnahme, WO-22).
    func activeWorkout() throws -> Workout?
    /// Startet ein neues Training. Es darf immer nur ein Training gleichzeitig laufen.
    func startWorkout(at date: Date, source: WorkoutSource, lockerNumber: String?) throws -> Workout
    func finish(_ workout: Workout, at date: Date) throws
    /// Abgeschlossene Trainings, neueste zuerst.
    func recentWorkouts(limit: Int) throws -> [Workout]
    func delete(_ workout: Workout) throws
}

public enum WorkoutRepositoryError: Error, Equatable {
    case workoutAlreadyActive
    case endBeforeStart
}

@MainActor
public final class SwiftDataWorkoutRepository: WorkoutRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func activeWorkout() throws -> Workout? {
        var descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.endedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func startWorkout(at date: Date, source: WorkoutSource, lockerNumber: String?) throws -> Workout {
        guard try activeWorkout() == nil else { throw WorkoutRepositoryError.workoutAlreadyActive }

        let workout = Workout(startedAt: date, source: source)
        workout.lockerNumber = lockerNumber
        context.insert(workout)
        try context.save()
        return workout
    }

    public func finish(_ workout: Workout, at date: Date) throws {
        guard date >= workout.startedAt else { throw WorkoutRepositoryError.endBeforeStart }
        workout.endedAt = date
        try context.save()
    }

    public func recentWorkouts(limit: Int) throws -> [Workout] {
        var descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.endedAt != nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor)
    }

    public func delete(_ workout: Workout) throws {
        context.delete(workout)
        try context.save()
    }
}

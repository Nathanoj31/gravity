import Domain
import Foundation
import SwiftData

/// Lesen und Schreiben von Trainings. Jede Änderung wird sofort gespeichert (NF-02).
@MainActor
public protocol WorkoutRepository: AnyObject {
    /// Das laufende Training, falls eines existiert (für die Wiederaufnahme, WO-22).
    func activeWorkout() throws -> Workout?
    func workout(withID id: UUID) throws -> Workout?
    /// Startet ein neues Training. Es darf immer nur ein Training gleichzeitig laufen.
    func startWorkout(at date: Date, source: WorkoutSource, lockerNumber: String?) throws -> Workout
    /// Legt ein bereits abgeschlossenes Training an (Nachtragen, WO-21).
    func createPastWorkout(start: Date, end: Date) throws -> Workout
    func finish(_ workout: Workout, at date: Date) throws
    /// Ändert Datum und Uhrzeit eines abgeschlossenen Trainings (WO-21).
    func reschedule(_ workout: Workout, start: Date, end: Date) throws
    /// Abgeschlossene Trainings, neueste zuerst.
    func recentWorkouts(limit: Int) throws -> [Workout]
    func delete(_ workout: Workout) throws

    /// Hängt eine Übung ans Ende des Trainings.
    @discardableResult
    func addExercise(_ exercise: Exercise, variant: ExerciseVariant?, to workout: Workout) throws -> WorkoutExercise
    func remove(_ entry: WorkoutExercise) throws
    /// Verschiebt eine Übung an eine neue Position (0-basiert).
    func move(_ entry: WorkoutExercise, to index: Int) throws
    /// Legt einen Satz an; bei mehreren Seiten (Unilateral, WO-08) mit gleicher Reihenfolge.
    @discardableResult
    func addSet(to entry: WorkoutExercise, type: SetType, sides: [SetSide]) throws -> [SetEntry]
    /// Fügt einen Satz an Position `order` ein und schiebt die folgenden Sätze nach hinten (z. B. Aufwärmsätze, WO-15).
    @discardableResult
    func insertSet(to entry: WorkoutExercise, type: SetType, sides: [SetSide], at order: Int) throws -> [SetEntry]
    func delete(_ sets: [SetEntry]) throws
    /// Legt den Partnersatz zu einer Satzgruppe an (WO-17).
    @discardableResult
    func addPartnerSet(to entry: WorkoutExercise, order: Int, type: SetType) throws -> SetEntry
    /// Speichert direkte Änderungen an Trainings, Übungen und Sätzen.
    func save() throws

    /// Die letzte abgeschlossene Ausführung derselben Übung auf demselben Gerät (WO-06, EX-05).
    func lastPerformance(of exercise: Exercise, variant: ExerciseVariant?, before date: Date) -> WorkoutExercise?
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

    public func workout(withID id: UUID) throws -> Workout? {
        var descriptor = FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func startWorkout(at date: Date, source: WorkoutSource, lockerNumber: String?) throws -> Workout {
        guard try activeWorkout() == nil else { throw WorkoutRepositoryError.workoutAlreadyActive }

        let workout = Workout(startedAt: date, source: source)
        let locker = lockerNumber?.trimmingCharacters(in: .whitespacesAndNewlines)
        workout.lockerNumber = locker?.isEmpty == false ? locker : nil
        context.insert(workout)
        try context.save()
        return workout
    }

    public func createPastWorkout(start: Date, end: Date) throws -> Workout {
        guard end >= start else { throw WorkoutRepositoryError.endBeforeStart }
        let workout = Workout(startedAt: start, source: .manual)
        workout.endedAt = end
        context.insert(workout)
        try context.save()
        return workout
    }

    public func finish(_ workout: Workout, at date: Date) throws {
        guard date >= workout.startedAt else { throw WorkoutRepositoryError.endBeforeStart }
        workout.endedAt = date
        try context.save()
    }

    public func reschedule(_ workout: Workout, start: Date, end: Date) throws {
        guard end >= start else { throw WorkoutRepositoryError.endBeforeStart }
        let shift = start.timeIntervalSince(workout.startedAt)
        workout.startedAt = start
        workout.endedAt = end
        for set in workout.orderedExercises.flatMap({ $0.sets ?? [] }) {
            set.completedAt = set.completedAt?.addingTimeInterval(shift)
        }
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

    public func save() throws {
        try context.save()
    }
}

// MARK: - Übungen und Sätze im Training

extension SwiftDataWorkoutRepository {
    @discardableResult
    public func addExercise(_ exercise: Exercise, variant: ExerciseVariant?, to workout: Workout) throws -> WorkoutExercise {
        let order = (workout.orderedExercises.last?.order ?? -1) + 1
        let entry = WorkoutExercise(order: order)
        context.insert(entry)
        entry.workout = workout
        entry.exercise = exercise
        entry.variant = variant
        try context.save()
        return entry
    }

    public func remove(_ entry: WorkoutExercise) throws {
        let workout = entry.workout
        let entryID = entry.id
        context.delete(entry)
        if let workout {
            renumber(workout.orderedExercises.filter { $0.id != entryID })
        }
        try context.save()
    }

    public func move(_ entry: WorkoutExercise, to index: Int) throws {
        guard let workout = entry.workout else { return }
        var ordered = workout.orderedExercises.filter { $0.id != entry.id }
        ordered.insert(entry, at: min(max(index, 0), ordered.count))
        renumber(ordered)
        try context.save()
    }

    @discardableResult
    public func addSet(to entry: WorkoutExercise, type: SetType, sides: [SetSide]) throws -> [SetEntry] {
        let order = entry.nextSetOrder
        let sets = (sides.isEmpty ? [.both] : sides).map { side in
            let set = SetEntry(order: order, type: type)
            set.side = side
            return set
        }
        for set in sets {
            context.insert(set)
            set.workoutExercise = entry
        }
        try context.save()
        return sets
    }

    @discardableResult
    public func insertSet(to entry: WorkoutExercise, type: SetType, sides: [SetSide], at order: Int) throws -> [SetEntry] {
        for set in entry.sets ?? [] where set.order >= order {
            set.order += 1
        }
        let sets = (sides.isEmpty ? [.both] : sides).map { side in
            let set = SetEntry(order: order, type: type)
            set.side = side
            return set
        }
        for set in sets {
            context.insert(set)
            set.workoutExercise = entry
        }
        try context.save()
        return sets
    }

    @discardableResult
    public func addPartnerSet(to entry: WorkoutExercise, order: Int, type: SetType) throws -> SetEntry {
        let set = SetEntry(order: order, type: type)
        set.participant = .partner
        context.insert(set)
        set.workoutExercise = entry
        try context.save()
        return set
    }

    public func delete(_ sets: [SetEntry]) throws {
        for set in sets {
            context.delete(set)
        }
        try context.save()
    }

    public func lastPerformance(of exercise: Exercise, variant: ExerciseVariant?, before date: Date) -> WorkoutExercise? {
        (exercise.workoutExercises ?? [])
            .filter { entry in
                guard let workout = entry.workout, workout.endedAt != nil, workout.startedAt < date else { return false }
                return entry.variant?.id == variant?.id && (entry.sets ?? []).contains(where: \.isCompleted)
            }
            .max { ($0.workout?.startedAt ?? .distantPast) < ($1.workout?.startedAt ?? .distantPast) }
    }

    private func renumber(_ entries: [WorkoutExercise]) {
        for (index, entry) in entries.enumerated() {
            entry.order = index
        }
    }
}

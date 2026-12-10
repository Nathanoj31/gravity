import Domain
import Foundation
import Persistence
import SwiftData

/// Zählt GtG-Sätze (Grease the Groove) mit einem Tipp: aus der App, dem Widget, der Live Activity oder der Watch.
///
/// Jeder Tipp legt einen echten, abgehakten Satz an. Alle Sätze eines Tages landen in einem GtG-Training
/// (`TrainingKind.gtg`), das beim ersten Satz angelegt wird und von Satz zu Satz wächst. So zählen sie für
/// Bestleistungen und Volumen, und Wochenziel und Serie sehen die Trainingsart.
@MainActor
public final class GtGLogger {
    public enum LogError: Error, Equatable {
        /// Die eingestellte Übung gibt es nicht (mehr).
        case exerciseMissing
    }

    private let context: ModelContext
    private let workouts: any WorkoutRepository
    private let exercises: any ExerciseRepository
    private let bodyMeasurements: any BodyMeasurementRepository
    private let calendar: Calendar
    private let loadSettings: @MainActor () -> GtGSettings

    public init(
        context: ModelContext,
        workouts: any WorkoutRepository,
        exercises: any ExerciseRepository,
        bodyMeasurements: any BodyMeasurementRepository,
        calendar: Calendar = .current,
        settings: @escaping @MainActor () -> GtGSettings = { GtGSettings.load() }
    ) {
        self.context = context
        self.workouts = workouts
        self.exercises = exercises
        self.bodyMeasurements = bodyMeasurements
        self.calendar = calendar
        loadSettings = settings
    }

    public var settings: GtGSettings {
        loadSettings()
    }

    /// Stand des Tages von `date`.
    public func progress(on date: Date = .now) -> GtGProgress {
        let sets = dayWorkouts(on: date).flatMap(\.gtgSets)
        return GtGProgress.on(date, sets: sets, settings: settings, calendar: calendar)
    }

    /// Ein Satz mit den eingestellten Wdh. zum Zeitpunkt `date`.
    @discardableResult
    public func logSet(at date: Date = .now) throws -> GtGProgress {
        let settings = settings
        guard let exercise = resolveExercise(settings) else { throw LogError.exerciseMissing }
        let workout = try dayWorkout(on: date)
        let entry = try workout.orderedExercises.first { $0.exercise?.id == exercise.id }
            ?? workouts.addExercise(exercise, variant: nil, to: workout)
        let usesBodyweight = exercise.kind.usesBodyweight
        let bodyweight = usesBodyweight ? (try? bodyMeasurements.latest(.bodyWeight))?.value : nil
        for set in try workouts.addSet(to: entry, type: .working, sides: [.both]) {
            set.reps = settings.repsPerSet
            set.bodyweightSnapshot = bodyweight
            set.completedAt = date
        }
        workout.startedAt = min(workout.startedAt, date)
        workout.endedAt = max(workout.endedAt ?? date, date)
        try workouts.save()
        return progress(on: date)
    }

    /// Nimmt den letzten Satz des Tages zurück. Bleibt das Training leer, verschwindet es ganz.
    @discardableResult
    public func undoLastSet(on date: Date = .now) throws -> GtGProgress {
        let candidates = dayWorkouts(on: date).flatMap { workout in
            workout.orderedExercises.flatMap { $0.sets ?? [] }.filter(\.isCompleted)
        }
        guard let last = candidates.max(by: { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }) else {
            return progress(on: date)
        }
        guard let entry = last.workoutExercise, let workout = entry.workout else {
            try workouts.delete([last])
            return progress(on: date)
        }
        let lastID = last.id
        let remainingSets = (entry.sets ?? []).filter { $0.id != lastID }
        let otherEntries = workout.orderedExercises.filter { $0.id != entry.id }
        if remainingSets.isEmpty, otherEntries.isEmpty {
            // Letzter Satz des Tages: das ganze GtG-Training entfernen (Übungen und Sätze hängen daran).
            try workouts.delete(workout)
        } else {
            try workouts.delete([last])
            if remainingSets.isEmpty {
                try workouts.remove(entry)
            }
            let dates = (remainingSets + otherEntries.flatMap { $0.sets ?? [] }).compactMap(\.completedAt)
            if let lastDate = dates.max() {
                workout.endedAt = lastDate
            }
            try workouts.save()
        }
        return progress(on: date)
    }

    // MARK: Intern

    private func dayWorkouts(on date: Date) -> [Workout] {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return (try? context.fetch(GravityQueries.gtgWorkouts(from: start, to: end))) ?? []
    }

    /// Das GtG-Training des Tages, beim ersten Satz neu angelegt.
    private func dayWorkout(on date: Date) throws -> Workout {
        if let existing = dayWorkouts(on: date).first { return existing }
        let workout = try workouts.createPastWorkout(start: date, end: date)
        workout.trainingKind = .gtg
        workout.title = String(localized: "GtG")
        try workouts.save()
        return workout
    }

    /// Gewählte Übung, sonst eine gleichnamige (z. B. „Klimmzüge“ aus der Grundliste).
    private func resolveExercise(_ settings: GtGSettings) -> Exercise? {
        if let id = settings.exerciseID, let exercise = try? exercises.exercise(withID: id) {
            return exercise
        }
        let all = (try? exercises.exercises(includeArchived: false)) ?? []
        return all.first { $0.name.localizedCaseInsensitiveCompare(settings.exerciseName) == .orderedSame }
    }
}

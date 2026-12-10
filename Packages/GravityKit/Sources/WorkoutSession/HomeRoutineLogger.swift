import Domain
import Foundation
import Persistence

/// Ein Halte-Versuch der Handstand-Vorlage: Beginn und gehaltene Sekunden.
public struct HoldAttempt: Hashable, Sendable, Identifiable {
    public var startedAt: Date
    public var seconds: Double

    public init(startedAt: Date, seconds: Double) {
        self.startedAt = startedAt
        self.seconds = max(seconds, 0)
    }

    public var id: Date { startedAt }
}

/// Speichert Zuhause-Einheiten, die ohne Live-Training laufen (Handstand mit Halte-Timer).
///
/// Die Einheit wird erst beim Abschließen als fertiges Training angelegt: Trainingsart `.home`,
/// Vorlage `HomeRoutine.handstand`, eine Übung mit je einem abgehakten Halte-Satz pro Versuch.
/// So zählt sie in Wochenziel, Serie, Kalender und Skill-Fortschritt, blockiert aber nie ein Gym-Training.
@MainActor
public struct HomeRoutineLogger {
    private let workouts: any WorkoutRepository
    private let exercises: any ExerciseRepository

    /// Zielzeit, wenn die Handstand-Übung keiner Skill-Stufe zugeordnet ist.
    public static let defaultHandstandTarget: Double = 30

    public init(workouts: any WorkoutRepository, exercises: any ExerciseRepository) {
        self.workouts = workouts
        self.exercises = exercises
    }

    /// Die Übung für die Handstand-Vorlage: zuerst eine Skill-Stufe „Handstand frei/Wand“, dann eine Übung
    /// namens „Handstand“; sonst wird sie als Halte-Übung mit Körpergewicht angelegt.
    public func handstandExercise() throws -> Exercise {
        let all = try exercises.exercises(includeArchived: false)
        for stageID in ["handstand.free", "handstand.wall"] {
            if let match = all.first(where: { $0.skillStageRaw == stageID }) { return match }
        }
        if let match = all.first(where: { $0.name.localizedCaseInsensitiveCompare(HomeRoutine.handstand.name) == .orderedSame }) {
            return match
        }
        return try exercises.createExercise(name: HomeRoutine.handstand.name, kind: .duration, equipment: .bodyweight, isUnilateral: false)
    }

    /// Zielzeit der Übung: Halte-Ziel ihrer Skill-Stufe, sonst `defaultHandstandTarget`.
    public static func target(for exercise: Exercise) -> Double {
        guard let stage = SkillCatalog.stage(withID: exercise.skillStageRaw) else { return defaultHandstandTarget }
        if case .hold(let seconds) = stage.skill.stages[stage.index].goal.metric { return seconds }
        return defaultHandstandTarget
    }

    /// Längste bisher gespeicherte Haltezeit der Übung.
    public static func best(of exercise: Exercise) -> Double? {
        (exercise.workoutExercises ?? [])
            .flatMap { $0.sets ?? [] }
            .filter(\.isCompleted)
            .compactMap(\.durationSeconds)
            .max()
    }

    /// Legt die Einheit als abgeschlossenes Training an; ohne Versuch passiert nichts.
    @discardableResult
    public func saveHandstand(_ attempts: [HoldAttempt], exercise: Exercise, endedAt: Date = .now) throws -> Workout? {
        let attempts = attempts.filter { $0.seconds >= 1 }.sorted { $0.startedAt < $1.startedAt }
        guard let first = attempts.first else { return nil }
        let workout = try workouts.createPastWorkout(start: first.startedAt, end: max(endedAt, first.startedAt))
        workout.trainingKind = .home
        workout.routineID = HomeRoutine.handstand.id
        workout.title = HomeRoutine.handstand.name
        let entry = try workouts.addExercise(exercise, variant: nil, to: workout)
        for attempt in attempts {
            for set in try workouts.addSet(to: entry, type: .working, sides: [.both]) {
                set.durationSeconds = attempt.seconds
                set.completedAt = attempt.startedAt.addingTimeInterval(attempt.seconds)
            }
        }
        try workouts.save()
        return workout
    }
}

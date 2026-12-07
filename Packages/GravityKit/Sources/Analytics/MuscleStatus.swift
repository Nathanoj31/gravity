import Domain
import Foundation
import Persistence
import RecoveryEngine
import StrengthEngine

/// Übersetzt gespeicherte Trainings in Eingaben für Regeneration und Belastung (BO-03, BO-04, AN-04).
@MainActor
public enum MuscleStatus {
    /// Ein Reiz je abgehaktem Arbeitssatz und betroffenem Muskel.
    public static func stimuli(from workouts: [Workout]) -> [MuscleStimulus] {
        workouts.flatMap { workout in
            workout.orderedExercises.flatMap { entry -> [MuscleStimulus] in
                guard let exercise = entry.exercise else { return [] }
                let roles = muscleRoles(of: exercise)
                guard !roles.isEmpty else { return [] }
                return countedSets(of: entry, exercise: exercise).flatMap { set -> [MuscleStimulus] in
                    let date = set.completedAt ?? workout.endedAt ?? workout.startedAt
                    return roles.map { MuscleStimulus(date: date, muscle: $0.key, role: $0.value, rir: set.rir) }
                }
            }
        }
    }

    /// Gewichtete Sätze und Volumen je Muskel (AN-04).
    public static func load(from workouts: [Workout]) -> [MuscleGroup: MuscleLoad] {
        let sessions = workouts.flatMap { workout in
            workout.orderedExercises.compactMap { entry -> (session: ExerciseSession, muscles: [MuscleGroup: MuscleRole])? in
                guard let exercise = entry.exercise else { return nil }
                guard let session = entry.exerciseSession else { return nil }
                return (session, muscleRoles(of: exercise))
            }
        }
        return MuscleVolumeCalculator().load(of: sessions)
    }

    /// Jüngstes Training je Muskel mit den Übungen, die ihn darin belastet haben (BO-03).
    ///
    /// Zählt wie die Regeneration nur abgehakte Arbeitssätze. Muskeln ohne solche Sätze fehlen.
    public static func lastSessions(from workouts: [Workout]) -> [MuscleGroup: MuscleLastSession] {
        var result: [MuscleGroup: MuscleLastSession] = [:]
        for workout in workouts.sorted(by: { $0.startedAt > $1.startedAt }) {
            for (muscle, session) in sessions(in: workout) where result[muscle] == nil {
                result[muscle] = session
            }
        }
        return result
    }

    /// Je Muskel die Übungen und der letzte Satz eines Trainings.
    private static func sessions(in workout: Workout) -> [MuscleGroup: MuscleLastSession] {
        var result: [MuscleGroup: MuscleLastSession] = [:]
        for entry in workout.orderedExercises {
            guard let exercise = entry.exercise else { continue }
            let completed = countedSets(of: entry, exercise: exercise)
            guard !completed.isEmpty else { continue }
            let lastSet = completed.compactMap(\.completedAt).max() ?? workout.endedAt ?? workout.startedAt
            for (muscle, role) in muscleRoles(of: exercise) {
                var session = result[muscle] ?? MuscleLastSession(
                    workoutID: workout.id,
                    workoutTitle: workout.displayTitle,
                    date: lastSet,
                    exercises: []
                )
                session.date = max(session.date, lastSet)
                session.exercises.append(.init(name: exercise.name, sets: completed.count, role: role))
                result[muscle] = session
            }
        }
        return result
    }

    /// Abgehakte Arbeitssätze einer Übung; unilaterale Sätze (links und rechts) zählen als ein Satz.
    private static func countedSets(of entry: WorkoutExercise, exercise: Exercise) -> [SetEntry] {
        entry.setGroups.compactMap { group in
            guard group.isCompleted, let set = group.sets.first,
                  set.logged(kind: exercise.kind).countsTowardStatistics else { return nil }
            return set
        }
    }

    public static func muscleRoles(of exercise: Exercise) -> [MuscleGroup: MuscleRole] {
        var roles: [MuscleGroup: MuscleRole] = [:]
        exercise.muscles(.secondary).forEach { roles[$0] = .secondary }
        exercise.muscles(.primary).forEach { roles[$0] = .primary }
        return roles
    }
}

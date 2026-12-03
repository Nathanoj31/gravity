import Domain
import Foundation
import Persistence
import RecoveryEngine
import StrengthEngine

/// Übersetzt gespeicherte Trainings in die Eingaben der Engines (BO-03, BO-04).
enum MuscleStatus {
    /// Ein Reiz je abgehaktem Arbeitssatz und betroffenem Muskel.
    static func stimuli(from workouts: [Workout]) -> [MuscleStimulus] {
        workouts.flatMap { workout in
            workout.orderedExercises.flatMap { entry -> [MuscleStimulus] in
                guard let exercise = entry.exercise else { return [] }
                let roles = muscleRoles(of: exercise)
                guard !roles.isEmpty else { return [] }
                return entry.setGroups.flatMap { group -> [MuscleStimulus] in
                    // Unilaterale Sätze (links und rechts) zählen als ein Satz.
                    guard group.isCompleted, let set = group.sets.first,
                          set.logged(kind: exercise.kind).countsTowardStatistics else { return [] }
                    let date = set.completedAt ?? workout.endedAt ?? workout.startedAt
                    return roles.map { MuscleStimulus(date: date, muscle: $0.key, role: $0.value, rir: set.rir) }
                }
            }
        }
    }

    /// Gewichtete Sätze und Volumen je Muskel.
    static func load(from workouts: [Workout]) -> [MuscleGroup: MuscleLoad] {
        let sessions = workouts.flatMap { workout in
            workout.orderedExercises.compactMap { entry -> (session: ExerciseSession, muscles: [MuscleGroup: MuscleRole])? in
                guard let exercise = entry.exercise else { return nil }
                let session = ExerciseSession(workoutID: workout.id, date: workout.startedAt, sets: entry.loggedSets)
                return (session, muscleRoles(of: exercise))
            }
        }
        return MuscleVolumeCalculator().load(of: sessions)
    }

    static func muscleRoles(of exercise: Exercise) -> [MuscleGroup: MuscleRole] {
        var roles: [MuscleGroup: MuscleRole] = [:]
        exercise.muscles(.secondary).forEach { roles[$0] = .secondary }
        exercise.muscles(.primary).forEach { roles[$0] = .primary }
        return roles
    }
}

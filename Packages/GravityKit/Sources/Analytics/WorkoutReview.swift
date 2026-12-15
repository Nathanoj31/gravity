import Domain
import Foundation
import Persistence
import StrengthEngine

/// Rückblick auf ein Training je Übung: bester Satz, Vergleich zur letzten Einheit, neue Rekorde.
///
/// Gleiche Regeln wie der Session-Score (`ExerciseProgressComparer`) und die Rekorde im Verlauf
/// (`PersonalRecordFinder`). Für die Seite „Letztes Training“ auf der Apple Watch.
public struct WorkoutReview: Sendable {
    public enum Trend: String, Sendable {
        case better, same, worse, new
    }

    public struct Item: Sendable {
        public var exerciseName: String
        public var kind: ExerciseKind
        /// Stärkster gewerteter Satz.
        public var best: SetValues?
        public var trend: Trend
        public var isRecord: Bool
    }

    public var items: [Item]
    /// Letztes Training mit demselben Plan-Tag, gegen das die Übungen verglichen werden.
    public var comparedTo: Date?

    public var records: [Item] { items.filter(\.isRecord) }
}

public extension WorkoutAnalytics {
    /// Rückblick auf ein gezähltes Training; `nil`, wenn es nicht dazugehört.
    func review(for workoutID: UUID) -> WorkoutReview? {
        guard let index = workouts.firstIndex(where: { $0.id == workoutID }) else { return nil }
        let workout = workouts[index]
        let earlier = workouts[..<index]
        let dayID = workout.planDay?.id
        var history: [UUID: [ExerciseSession]] = [:]
        // Letzte Einheit der Übung am selben Plan-Tag (passt zu `comparedTo`); Rekorde zählen über alle Trainings.
        var sameDay: [UUID: ExerciseSession] = [:]
        for previous in earlier {
            for entry in previous.orderedExercises {
                guard let id = entry.exercise?.id, let session = entry.exerciseSession, !session.countedSets.isEmpty else { continue }
                history[id, default: []].append(session)
                if dayID != nil, previous.planDay?.id == dayID { sameDay[id] = session }
            }
        }
        let finder = PersonalRecordFinder()
        let comparer = ExerciseProgressComparer()
        var items: [WorkoutReview.Item] = []
        for entry in workout.orderedExercises {
            guard let exercise = entry.exercise, let session = entry.exerciseSession, !session.countedSets.isEmpty else { continue }
            let previous = history[exercise.id, default: []]
            let trend = Self.trend(comparer.progress(of: session, previous: sameDay[exercise.id] ?? previous.last))
            items.append(WorkoutReview.Item(
                exerciseName: exercise.name,
                kind: exercise.kind,
                best: Self.strongest(session.countedSets)?.values,
                trend: trend,
                isRecord: !finder.newRecords(in: session, history: previous).isEmpty
            ))
        }
        let comparedTo = dayID.flatMap { id in earlier.last { $0.planDay?.id == id }?.startedAt }
        return WorkoutReview(items: items, comparedTo: comparedTo)
    }

    private static func trend(_ progress: ExerciseProgress) -> WorkoutReview.Trend {
        switch progress {
        case .better: .better
        case .same: .same
        case .worse: .worse
        case .new: .new
        }
    }

    /// Satz mit der höchsten geschätzten Leistung: Last mal Wdh.-Faktor (Epley), sonst Wdh. bzw. Dauer.
    private static func strongest(_ sets: [LoggedSet]) -> LoggedSet? {
        sets.max { strength(of: $0) < strength(of: $1) }
    }

    private static func strength(of set: LoggedSet) -> Double {
        let values = set.values
        let reps = Double(values.reps ?? 0)
        let load = values.weight ?? values.addedWeight ?? -(values.assistWeight ?? 0)
        if values.reps != nil {
            return (load + 1_000) * (1 + reps / 30)
        }
        return values.durationSeconds ?? values.distanceMeters ?? 0
    }
}

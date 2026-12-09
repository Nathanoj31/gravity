import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine
import SwiftData

/// Stand und Prognose eines Ziels aus dem Verlauf der Übung (AN-16).
@MainActor
public enum GoalReport {
    /// - Parameter exercise: Übung des Ziels; `nil`, wenn sie gelöscht wurde (dann ohne Verlauf).
    public static func progress(
        for goal: TrainingGoal,
        exercise: Exercise?,
        now: Date = .now,
        forecaster: GoalForecaster = GoalForecaster()
    ) -> GoalProgress {
        let sessions = exercise.map { ExerciseHistory(exercise: $0).sessions } ?? []
        return progress(for: goal, sessions: sessions, now: now, forecaster: forecaster)
    }

    /// Gleiche Rechnung auf fertigen Einheiten, z. B. für Tests.
    nonisolated public static func progress(
        for goal: TrainingGoal,
        sessions: [ExerciseSession],
        now: Date = .now,
        forecaster: GoalForecaster = GoalForecaster()
    ) -> GoalProgress {
        let measure = GoalMeasure()
        let sorted = sessions.sorted { $0.date < $1.date }
        let points = sorted.compactMap { session in
            measure.value(in: session, metric: goal.metric).map { GoalPoint(date: session.date, value: $0) }
        }
        // Erreicht zählt ab dem ersten Training, das das Ziel wirklich erfüllt – auch vor dem Anlegen,
        // dann ist das Ziel sofort geschafft. Ein gespeichertes Datum gewinnt, damit „Geschafft“ stabil bleibt.
        let achievedAt = goal.achievedAt ?? sorted.first { measure.isAchieved(in: $0, metric: goal.metric, target: goal.target) }?.date
        return GoalProgress(
            goal: goal,
            points: points,
            best: points.map(\.value).max(),
            forecast: forecaster.forecast(points: points, target: goal.target, achievedAt: achievedAt, now: now)
        )
    }
}

/// Ein Ziel mit seiner Übung und dem berechneten Stand, fertig für die Anzeige.
@MainActor
public struct GoalStatus: Identifiable {
    public let progress: GoalProgress
    /// `nil`, wenn die Übung gelöscht wurde.
    public let exercise: Exercise?

    public var id: UUID { progress.goal.id }
    public var goal: TrainingGoal { progress.goal }

    /// Erreicht laut Verlauf, aber noch nicht als geschafft gespeichert.
    public var newlyAchievedAt: Date? {
        guard goal.achievedAt == nil, case .reached(let date) = progress.forecast else { return nil }
        return date
    }
}

public extension GoalReport {
    /// Stand aller Ziele; die Übungen werden über ihre ID aus der Datenbank gelesen.
    static func statuses(for goals: [TrainingGoal], in context: ModelContext, now: Date = .now) -> [GoalStatus] {
        goals.map { goal in
            let exerciseID = goal.exerciseID
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == exerciseID })
            descriptor.fetchLimit = 1
            let exercise = (try? context.fetch(descriptor))?.first
            return GoalStatus(progress: progress(for: goal, exercise: exercise, now: now), exercise: exercise)
        }
    }
}

public extension TrainingGoals {
    /// Speichert, wann Ziele laut Verlauf erreicht wurden. Gibt zurück, ob sich etwas geändert hat.
    @MainActor
    @discardableResult
    mutating func recordAchievements(_ statuses: [GoalStatus]) -> Bool {
        var changed = false
        for status in statuses {
            if let date = status.newlyAchievedAt, markAchieved(status.id, at: date) {
                changed = true
            }
        }
        return changed
    }
}

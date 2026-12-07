import Foundation

/// Stand des Wochenziels (AN-05). Das Ziel zählt Trainingstage, nicht einzelne Trainings:
/// Zwei Einheiten am selben Tag bringen dich dem Ziel nur einen Tag näher.
public struct WeeklyGoalProgress: Hashable, Sendable {
    /// Trainingstage in der Woche.
    public var days: Int
    /// Einzelne Trainings in der Woche (≥ `days`).
    public var sessions: Int
    /// Ziel an Trainingstagen pro Woche.
    public var target: Int

    public init(days: Int, sessions: Int, target: Int) {
        self.days = days
        self.sessions = sessions
        self.target = max(target, 1)
    }

    public init(stats: PeriodStats, target: Int) {
        self.init(days: stats.trainingDays, sessions: stats.workouts, target: target)
    }

    public var isReached: Bool {
        days >= target
    }

    /// Trainingstage über dem Ziel, z. B. 1 bei 4 von 3.
    public var surplus: Int {
        max(days - target, 0)
    }

    /// Noch fehlende Trainingstage bis zum Ziel.
    public var remaining: Int {
        max(target - days, 0)
    }

    /// Anteil für einen Fortschrittsbalken, höchstens 1.
    public var fraction: Double {
        min(Double(days) / Double(target), 1)
    }
}

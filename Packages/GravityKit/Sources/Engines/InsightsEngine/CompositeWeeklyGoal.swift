import Domain
import Foundation

/// Stand eines Bausteins des Wochenziels in einer Woche, z. B. Handstand 3 von 5.
public struct WeeklyGoalPart: Hashable, Sendable, Identifiable {
    public var activity: GoalActivity
    /// Tage in der Woche, an denen der Baustein erledigt ist.
    public var done: Int
    /// Ziel nach Abzug geplanter Ruhetage.
    public var target: Int
    /// Geplante Wochentage (0 = Mo); für Hinweise wie „Sa offen“.
    public var plannedWeekdays: Set<Int>

    public init(activity: GoalActivity, done: Int, target: Int, plannedWeekdays: Set<Int> = []) {
        self.activity = activity
        self.done = done
        self.target = max(target, 0)
        self.plannedWeekdays = plannedWeekdays
    }

    public var id: String { activity.key }
    public var isReached: Bool { done >= target }
    /// Erledigt, höchstens bis zum Ziel; ein Überschuss gleicht andere Bausteine nicht aus.
    public var cappedDone: Int { min(done, target) }
}

/// Stand des zusammengesetzten Wochenziels einer Woche (Home-Kopf, Widget, Serie).
public struct CompositeGoalProgress: Hashable, Sendable {
    public var parts: [WeeklyGoalPart]
    public var homeShare: Double
    /// Zählen die Bausteine außer Gym in dieser Woche schon für die Serie (`WeeklyGoalPlan.homeRulesSince`)?
    public var includesHome: Bool

    public init(parts: [WeeklyGoalPart], homeShare: Double, includesHome: Bool) {
        self.parts = parts
        self.homeShare = homeShare
        self.includesHome = includesHome
    }

    public var gym: WeeklyGoalPart? { parts.first { $0.activity.isGym } }
    public var homeParts: [WeeklyGoalPart] { parts.filter { !$0.activity.isGym } }

    /// Alle Einheiten mit Ziel, gekappt je Baustein: „5 / 9 Einheiten“.
    public var unitsDone: Int { parts.reduce(0) { $0 + $1.cappedDone } }
    public var unitsTarget: Int { parts.reduce(0) { $0 + $1.target } }

    public var homeTarget: Int { homeParts.reduce(0) { $0 + $1.target } }
    public var homeDone: Int { homeParts.reduce(0) { $0 + $1.cappedDone } }

    /// Anteil der Bausteine außer Gym, 1 ohne Ziel.
    public var homeFraction: Double {
        homeTarget == 0 ? 1 : Double(homeDone) / Double(homeTarget)
    }

    /// Ganze Woche Ruhe: kein Baustein hat ein Ziel. Überbrückt die Serie.
    public var isRestWeek: Bool { unitsTarget == 0 }

    public var isGymReached: Bool { gym?.isReached ?? true }

    /// Regel 6C: Gym voll und die übrigen Bausteine zusammen mindestens `homeShare`.
    public var isReached: Bool {
        guard !isRestWeek else { return false }
        guard includesHome else { return isGymReached }
        return isGymReached && homeFraction + 0.000_1 >= homeShare
    }

    /// Wie viele Einheiten außer Gym noch fehlen, bis `homeShare` erreicht ist.
    public var homeMissingForStreak: Int {
        guard includesHome, homeTarget > 0 else { return 0 }
        let needed = Int((Double(homeTarget) * homeShare - 0.000_1).rounded(.up))
        return max(needed - homeDone, 0)
    }
}

/// Rechnet Wochenziel und Serie aus einem `ActivityLog` nach dem `WeeklyGoalPlan` (Regel 6C).
public struct WeeklyGoalRule: Sendable {
    public var plan: WeeklyGoalPlan
    public var restDays: PlannedRestDays
    public var calendar: Calendar

    public init(plan: WeeklyGoalPlan, restDays: PlannedRestDays = PlannedRestDays(), calendar: Calendar = .gravity) {
        self.plan = plan
        self.restDays = restDays
        self.calendar = calendar
    }

    private func interval(forWeekStarting start: Date) -> DateInterval {
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start.addingTimeInterval(7 * 86_400)
        return DateInterval(start: start, end: end)
    }

    /// Stand der Woche ab `weekStart`; nur Tage bis `until` zählen (Std.: ganze Woche).
    public func progress(forWeekStarting weekStart: Date, log: ActivityLog, until: Date? = nil) -> CompositeGoalProgress {
        let week = interval(forWeekStarting: weekStart)
        let includesHome = weekStart >= plan.homeRulesSince
        let rows = plan.rows.filter { $0.target > 0 && (includesHome || $0.activity.isGym) }
        let lastDay = until.map { calendar.startOfDay(for: $0) }
        var counts: [GoalActivity: Int] = [:]
        for (day, activities) in log.days where week.contains(day) {
            if let lastDay, day > lastDay { continue }
            for activity in activities { counts[activity, default: 0] += 1 }
        }
        let parts = rows.map { row in
            let target = restDays.weeklyTarget(row.target, week: week, calendar: calendar)
            return WeeklyGoalPart(activity: row.activity, done: counts[row.activity] ?? 0, target: target, plannedWeekdays: row.weekdays)
        }
        return CompositeGoalProgress(parts: parts, homeShare: plan.homeShare, includesHome: includesHome)
    }

    public func progress(containing date: Date, log: ActivityLog) -> CompositeGoalProgress {
        progress(forWeekStarting: calendar.startOfWeek(for: date), log: log)
    }

    /// Tag, an dem die Woche das Ziel erreicht hat, oder `nil`.
    public func reachedDay(forWeekStarting weekStart: Date, log: ActivityLog) -> Date? {
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { continue }
            if progress(forWeekStarting: weekStart, log: log, until: day).isReached { return day }
        }
        return nil
    }

    /// Serie in Wochen; die laufende Woche zählt, sobald ihr Ziel erreicht ist, und bricht die Serie nicht.
    public func streaks(log: ActivityLog, now: Date) -> StreakResult {
        let currentWeek = calendar.startOfWeek(for: now)
        let pastDays = log.days.keys.filter { $0 <= now }
        let thisWeek = log.gymDays.filter { calendar.startOfWeek(for: $0) == currentWeek && $0 <= now }.count
        guard let first = pastDays.min().map({ calendar.startOfWeek(for: $0) }) else {
            return StreakResult(current: 0, longest: 0, thisWeek: 0)
        }
        return StreakCalculator.run(from: first, to: currentWeek, calendar: calendar, thisWeek: thisWeek) { week in
            let status = progress(forWeekStarting: week, log: log)
            if status.isRestWeek { return .bridged }
            return status.isReached ? .reached : .missed
        }
    }
}

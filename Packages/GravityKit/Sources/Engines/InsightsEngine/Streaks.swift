import Domain
import Foundation

/// Streak in Wochen: Eine Woche zählt, wenn das Ziel an Trainingstagen erreicht ist (AN-05).
///
/// Gezählt werden Trainingstage, nicht einzelne Trainings: Zwei Einheiten am selben Tag sind ein Tag.
/// Geplante Ruhetage (`PlannedRestDays`) senken das Ziel einer Woche, wenn sonst zu wenige Tage frei bleiben;
/// eine Woche ganz in Ruhe überbrückt die Serie.
public struct StreakResult: Hashable, Sendable {
    public var current: Int
    public var longest: Int
    /// Trainingstage in der laufenden Woche.
    public var thisWeek: Int
}

public struct StreakCalculator: Sendable {
    public var weeklyTarget: Int
    public var restDays: PlannedRestDays
    public var calendar: Calendar

    public init(weeklyTarget: Int = 3, restDays: PlannedRestDays = PlannedRestDays(), calendar: Calendar = .gravity) {
        self.weeklyTarget = max(weeklyTarget, 1)
        self.restDays = restDays
        self.calendar = calendar
    }

    /// Ziel der Woche ab `weekStart` nach Abzug geplanter Ruhetage; 0 heißt „ganze Woche Ruhe“.
    public func target(forWeekStarting weekStart: Date) -> Int {
        let end = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart.addingTimeInterval(7 * 86_400)
        return restDays.weeklyTarget(weeklyTarget, week: DateInterval(start: weekStart, end: end), calendar: calendar)
    }

    /// Die laufende Woche bricht den Streak nicht, solange sie noch nicht vorbei ist;
    /// sie zählt mit, sobald das Ziel erreicht ist. Wochen ganz in Ruhe werden übersprungen.
    public func streaks(for dates: [Date], now: Date) -> StreakResult {
        let days = Set(dates.filter { $0 <= now }.map { calendar.startOfDay(for: $0) })
        let counts = Dictionary(grouping: days) { calendar.startOfWeek(for: $0) }
            .mapValues(\.count)
        let currentWeek = calendar.startOfWeek(for: now)
        let thisWeek = counts[currentWeek] ?? 0
        let earliest = counts.keys.min() ?? currentWeek
        return Self.run(from: earliest, to: currentWeek, calendar: calendar, thisWeek: thisWeek) { week in
            let weekTarget = target(forWeekStarting: week)
            if weekTarget == 0 { return .bridged }
            return (counts[week] ?? 0) >= weekTarget ? .reached : .missed
        }
    }

    /// Ergebnis einer Woche für die Serie.
    public enum WeekOutcome: Sendable {
        case reached, missed, bridged
    }

    /// Gemeinsame Serien-Regel für Gym-Ziel und zusammengesetztes Wochenziel (`WeeklyGoalRule`).
    static func run(
        from earliest: Date,
        to currentWeek: Date,
        calendar: Calendar,
        thisWeek: Int,
        outcome: (Date) -> WeekOutcome
    ) -> StreakResult {
        func previous(_ week: Date) -> Date {
            calendar.date(byAdding: .day, value: -7, to: week).map { calendar.startOfWeek(for: $0) } ?? week
        }
        func next(_ week: Date) -> Date {
            calendar.date(byAdding: .day, value: 7, to: week).map { calendar.startOfWeek(for: $0) } ?? week.addingTimeInterval(8 * 86_400)
        }
        var weeks: [Date] = []
        var week = earliest
        while week <= currentWeek {
            weeks.append(week)
            week = next(week)
        }
        if weeks.last != currentWeek { weeks.append(currentWeek) }
        let outcomes = Dictionary(weeks.map { ($0, outcome($0)) }) { first, _ in first }

        var current = outcomes[currentWeek] == .reached ? 1 : 0
        week = previous(currentWeek)
        backwards: while week >= earliest {
            switch outcomes[week] ?? outcome(week) {
            case .bridged: break
            case .reached: current += 1
            case .missed: break backwards
            }
            week = previous(week)
        }
        let longest = longestRun(weeks: weeks, outcomes: outcomes, currentWeek: currentWeek)
        return StreakResult(current: current, longest: max(longest, current), thisWeek: thisWeek)
    }

    /// Längste Folge erreichter Wochen; Ruhewochen überbrücken, die laufende Woche bricht nichts.
    private static func longestRun(weeks: [Date], outcomes: [Date: WeekOutcome], currentWeek: Date) -> Int {
        var longest = 0
        var run = 0
        for week in weeks {
            switch outcomes[week] ?? .missed {
            case .bridged: break
            case .reached:
                run += 1
                longest = max(longest, run)
            case .missed:
                if week != currentWeek { run = 0 }
            }
        }
        return longest
    }

    /// Trainingstage für die Kalender-Heatmap: Anzahl Trainings je Tag.
    public func heatmap(for dates: [Date]) -> [Date: Int] {
        Dictionary(grouping: dates) { calendar.startOfDay(for: $0) }.mapValues(\.count)
    }
}

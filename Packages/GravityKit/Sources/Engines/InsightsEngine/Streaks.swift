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

        let currentTarget = target(forWeekStarting: currentWeek)
        var current = currentTarget > 0 && thisWeek >= currentTarget ? 1 : 0
        var week = previousWeek(currentWeek)
        let earliest = counts.keys.min() ?? currentWeek
        while week >= earliest {
            let target = target(forWeekStarting: week)
            if target > 0 {
                guard (counts[week] ?? 0) >= target else { break }
                current += 1
            }
            week = previousWeek(week)
        }

        var longest = 0
        var run = 0
        week = earliest
        while week <= currentWeek {
            let target = target(forWeekStarting: week)
            if target > 0 {
                if (counts[week] ?? 0) >= target {
                    run += 1
                    longest = max(longest, run)
                } else if week != currentWeek {
                    run = 0
                }
            }
            week = nextWeek(week)
        }
        return StreakResult(current: current, longest: max(longest, current), thisWeek: thisWeek)
    }

    /// Trainingstage für die Kalender-Heatmap: Anzahl Trainings je Tag.
    public func heatmap(for dates: [Date]) -> [Date: Int] {
        Dictionary(grouping: dates) { calendar.startOfDay(for: $0) }.mapValues(\.count)
    }

    private func previousWeek(_ week: Date) -> Date {
        calendar.date(byAdding: .day, value: -7, to: week).map { calendar.startOfWeek(for: $0) } ?? week
    }

    private func nextWeek(_ week: Date) -> Date {
        calendar.date(byAdding: .day, value: 7, to: week).map { calendar.startOfWeek(for: $0) } ?? week.addingTimeInterval(8 * 86_400)
    }
}

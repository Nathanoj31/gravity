import Foundation

/// Streak in Wochen: Eine Woche zählt, wenn das Ziel an Trainingstagen erreicht ist (AN-05).
///
/// Gezählt werden Trainingstage, nicht einzelne Trainings: Zwei Einheiten am selben Tag sind ein Tag.
public struct StreakResult: Hashable, Sendable {
    public var current: Int
    public var longest: Int
    /// Trainingstage in der laufenden Woche.
    public var thisWeek: Int
}

public struct StreakCalculator: Sendable {
    public var weeklyTarget: Int
    public var calendar: Calendar

    public init(weeklyTarget: Int = 3, calendar: Calendar = .gravity) {
        self.weeklyTarget = max(weeklyTarget, 1)
        self.calendar = calendar
    }

    /// Die laufende Woche bricht den Streak nicht, solange sie noch nicht vorbei ist;
    /// sie zählt mit, sobald das Ziel erreicht ist.
    public func streaks(for dates: [Date], now: Date) -> StreakResult {
        let days = Set(dates.filter { $0 <= now }.map { calendar.startOfDay(for: $0) })
        let counts = Dictionary(grouping: days) { calendar.startOfWeek(for: $0) }
            .mapValues(\.count)
        let currentWeek = calendar.startOfWeek(for: now)
        let thisWeek = counts[currentWeek] ?? 0

        var current = thisWeek >= weeklyTarget ? 1 : 0
        var week = previousWeek(currentWeek)
        while (counts[week] ?? 0) >= weeklyTarget {
            current += 1
            week = previousWeek(week)
        }

        var longest = 0
        var run = 0
        var lastWeek: Date?
        for week in counts.keys.sorted() where (counts[week] ?? 0) >= weeklyTarget {
            if let lastWeek, previousWeek(week) == lastWeek {
                run += 1
            } else {
                run = 1
            }
            longest = max(longest, run)
            lastWeek = week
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
}

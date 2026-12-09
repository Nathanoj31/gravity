import Domain
import Foundation
import InsightsEngine
import Testing

/// Geplante Ruhetage brechen die Serie nicht (AN-05).
struct PlannedRestDaysTests {
    private let calendar = Calendar.gravity
    /// Montag, 1. Dezember 2025, 18 Uhr.
    private let monday = Date(timeIntervalSince1970: 1_764_612_000)

    private func day(_ offset: Int) -> Date {
        monday.addingTimeInterval(Double(offset) * 86_400)
    }

    private func restDays(_ offsets: [Int]) -> PlannedRestDays {
        var days = PlannedRestDays()
        for offset in offsets {
            days.set(true, on: day(offset), calendar: calendar, now: day(0))
        }
        return days
    }

    @Test func storageRoundTrips() {
        let days = restDays([0, 3])
        let restored = PlannedRestDays(storage: days.storage)
        #expect(restored == days)
        #expect(restored.contains(day(3), calendar: calendar))
        #expect(!restored.contains(day(1), calendar: calendar))
        #expect(PlannedRestDays(storage: "kaputt,,2025-12-01").keys == ["2025-12-01"])
    }

    @Test func removingARestDay() {
        var days = restDays([0])
        days.set(false, on: day(0), calendar: calendar, now: day(0))
        #expect(days.isEmpty)
    }

    @Test func normalRestDaysKeepTheTarget() {
        // Vier Ruhetage lassen drei freie Tage: Ziel 3 bleibt.
        let calculator = StreakCalculator(weeklyTarget: 3, restDays: restDays([1, 3, 5, 6]), calendar: calendar)
        #expect(calculator.target(forWeekStarting: calendar.startOfDay(for: day(0))) == 3)
    }

    @Test func longBreakLowersTheTarget() {
        // Urlaub Mo–Fr: nur Sa und So frei, Ziel sinkt auf 2.
        let calculator = StreakCalculator(weeklyTarget: 3, restDays: restDays(Array(0...4)), calendar: calendar)
        #expect(calculator.target(forWeekStarting: calendar.startOfDay(for: day(0))) == 2)
    }

    @Test func restWeekBridgesTheStreak() {
        // Zwei Wochen mit Ziel, dann eine Woche Urlaub, dann wieder eine Woche mit Ziel.
        let dates = [-14, -13, -7, -6, 7, 8].map(day)
        let without = StreakCalculator(weeklyTarget: 2, calendar: calendar).streaks(for: dates, now: day(10))
        #expect(without.current == 1)

        let calculator = StreakCalculator(weeklyTarget: 2, restDays: restDays(Array(0...6)), calendar: calendar)
        let result = calculator.streaks(for: dates, now: day(10))
        #expect(result.current == 3)
        #expect(result.longest == 3)
    }

    @Test func shortenedWeekCountsWithFewerDays() {
        // Woche mit fünf Ruhetagen: ein Training an einem der zwei freien Tage reicht nicht, zwei schon.
        let rest = restDays(Array(0...4))
        let calculator = StreakCalculator(weeklyTarget: 3, restDays: rest, calendar: calendar)
        #expect(calculator.streaks(for: [day(5)], now: day(13)).longest == 0)
        #expect(calculator.streaks(for: [day(5), day(6)], now: day(13)).longest == 1)
    }

    @Test func currentRestWeekDoesNotBreak() {
        let dates = [-7, -6].map(day)
        let calculator = StreakCalculator(weeklyTarget: 2, restDays: restDays(Array(0...6)), calendar: calendar)
        #expect(calculator.streaks(for: dates, now: day(3)).current == 1)
    }
}

import Foundation
import GymOccupancyService
import Testing

struct OccupancySummaryTests {
    private let slots = [
        OccupancySlot(hour: 6, percentage: 8),
        OccupancySlot(hour: 12, percentage: 30),
        OccupancySlot(hour: 17, percentage: 70, isCurrent: true),
        OccupancySlot(hour: 18, percentage: 90, isFuture: true),
        OccupancySlot(hour: 21, percentage: 20, isFuture: true),
        OccupancySlot(hour: 22, percentage: 20, isFuture: true),
    ]

    @Test func findsPeakAndAverage() {
        let summary = OccupancyDaySummary(slots: slots)
        #expect(summary.peak?.hour == 18)
        #expect(summary.average == 40)
    }

    @Test func quietestOnlyLooksAhead() {
        let summary = OccupancyDaySummary(slots: slots, limit: 2)
        #expect(summary.quietest.map { $0.hour } == [21, 22])
    }

    @Test func quietestUsesWholeDayWithoutForecast() {
        let past = slots.map { OccupancySlot(hour: $0.hour, percentage: $0.percentage) }
        let summary = OccupancyDaySummary(slots: past, limit: 1)
        #expect(summary.quietest.first?.hour == 6)
    }

    @Test func emptyDayHasNoValues() {
        let summary = OccupancyDaySummary(slots: [])
        #expect(summary.peak == nil)
        #expect(summary.average == nil)
        #expect(summary.quietest.isEmpty)
    }

    @Test func weekPeakAndAverages() {
        let week = GymWeekOccupancy(fetchedAt: .now, days: [.mon: slots, .tue: [OccupancySlot(hour: 9, percentage: 10)]])
        #expect(week.weekPeak == 90)
        #expect(week.averages()[.tue] == 10)
        #expect(week.averages()[.sun] == nil)
    }
}

struct OccupancyPhaseTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }

    /// Samstag, 5. Dezember 2026, zur angegebenen Stunde.
    private func saturday(hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: hour, minute: 44)) ?? .now
    }

    private let day = (9...19).map { OccupancySlot(hour: $0, percentage: 20) }

    @Test func otherDaysAreTypical() {
        let week = GymWeekOccupancy(fetchedAt: .now, days: [.mon: day, .sat: day])
        let phase = week.phase(of: day[0], on: .mon, now: saturday(hour: 12), calendar: calendar)
        #expect(phase == .typical)
    }

    @Test func todaySplitsIntoPastAndUpcoming() {
        let week = GymWeekOccupancy(fetchedAt: .now, days: [.sat: day])
        let now = saturday(hour: 12)
        #expect(week.phase(of: day[0], on: .sat, now: now, calendar: calendar) == .past)
        #expect(week.phase(of: day[5], on: .sat, now: now, calendar: calendar) == .upcoming)
    }

    @Test func closedAtNightOpensLater() {
        let week = GymWeekOccupancy(fetchedAt: .now, days: [.sat: day])
        #expect(week.todayStatus(now: saturday(hour: 0), calendar: calendar) == .opensLater(hour: 9))
    }

    @Test func closedInTheEveningPointsToNextDay() {
        let week = GymWeekOccupancy(fetchedAt: .now, days: [.sat: day, .mon: day])
        #expect(week.todayStatus(now: saturday(hour: 22), calendar: calendar) == .closedForToday(nextDay: .mon, hour: 9))
    }

    @Test func currentSlotMeansOpen() {
        var slots = day
        slots[3].isCurrent = true
        let week = GymWeekOccupancy(fetchedAt: .now, days: [.sat: slots])
        #expect(week.todayStatus(now: saturday(hour: 12), calendar: calendar) == .open(slots[3]))
    }
}

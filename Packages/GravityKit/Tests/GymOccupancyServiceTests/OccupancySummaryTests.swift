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

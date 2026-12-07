@testable import DesignSystem
import Foundation
import Testing

struct TimeRangeTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    @Test func currentMonthEndsWithToday() {
        let interval = TimeRange.month.interval(now: date(2026, 12, 4), calendar: calendar)
        #expect(interval.start == date(2026, 11, 5, hour: 0))
        #expect(interval.end == date(2026, 12, 5, hour: 0))
    }

    @Test func offsetShiftsByWholeRanges() {
        let interval = TimeRange.week.interval(offset: -1, now: date(2026, 12, 4), calendar: calendar)
        #expect(interval.start == date(2026, 11, 21, hour: 0))
        #expect(interval.end == date(2026, 11, 28, hour: 0))
    }

    @Test func allStartsInThePast() {
        let interval = TimeRange.all.interval(offset: -3, now: date(2026, 12, 4), calendar: calendar)
        #expect(interval.start == .distantPast)
        #expect(interval.end == date(2026, 12, 5, hour: 0))
    }

    @Test func selectionResetsOffsetWhenRangeChanges() {
        var selection = TimeRangeSelection(range: .month)
        #expect(!selection.canStepForward)
        selection.stepBack()
        selection.stepBack()
        #expect(selection.offset == -2)
        selection.stepForward()
        #expect(selection.offset == -1)
        selection.range = .year
        #expect(selection.offset == 0)
        selection.stepForward()
        #expect(selection.offset == 0)
    }

    @Test func allCannotStepOrCompare() {
        var selection = TimeRangeSelection(range: .all, offset: -2)
        #expect(selection.offset == 0)
        selection.stepBack()
        #expect(selection.offset == 0)
        #expect(selection.previousInterval(calendar: calendar) == nil)
    }

    @Test func previousIntervalEndsWhereCurrentStarts() throws {
        let selection = TimeRangeSelection(range: .quarter)
        let now = date(2026, 12, 4)
        let previous = try #require(selection.previousInterval(now: now, calendar: calendar))
        #expect(previous.end == selection.interval(now: now, calendar: calendar).start)
    }
}

struct MetricTrendTests {
    @Test func higherIsBetterMarksImprovement() throws {
        let trend = try #require(MetricTrend(current: 110, previous: 100))
        #expect(trend.direction == .increase)
        #expect(trend.isImprovement == true)
        #expect(trend.text == "+10 %")
    }

    @Test func lowerIsBetterInvertsRating() throws {
        let trend = try #require(MetricTrend(current: 90, previous: 100, higherIsBetter: false))
        #expect(trend.direction == .decrease)
        #expect(trend.isImprovement == true)
    }

    @Test func neutralAndFlatHaveNoRating() throws {
        let kilograms: (Double) -> String = { "\($0) kg" }
        let neutral = try #require(MetricTrend(current: 82, previous: 81, higherIsBetter: nil, formatDifference: kilograms))
        #expect(neutral.isImprovement == nil)
        #expect(neutral.text == "+1.0 kg")
        let flat = try #require(MetricTrend(current: 5, previous: 5))
        #expect(flat.direction == .unchanged)
        #expect(flat.isImprovement == nil)
    }

    @Test func percentAgainstZeroIsUnavailable() {
        #expect(MetricTrend(current: 5, previous: 0) == nil)
    }
}

struct RangeScaleTests {
    @Test(arguments: [
        (-5.0, 0),
        (0.0, 0),
        (24.9, 0),
        (25.0, 1),
        (60.0, 2),
        (100.0, 3),
    ])
    func findsBandForValue(value: Double, expected: Int) {
        #expect(RangeScale.bandIndex(for: value, lowerBounds: [0, 25, 50, 75]) == expected)
    }

    @Test func noBandsMeansNoIndex() {
        #expect(RangeScale.bandIndex(for: 3, lowerBounds: []) == nil)
    }
}

struct DetailFormatTests {
    @Test func percentChangeHasSign() {
        #expect(GravityFormat.percentChange(from: 100, to: 112) == "+12 %")
        #expect(GravityFormat.percentChange(from: 100, to: 96) == "−4 %")
        #expect(GravityFormat.percentChange(from: 100, to: 100) == "±0 %")
        #expect(GravityFormat.percentChange(from: 0, to: 3) == nil)
    }

    @Test func dateRangeForAllIsNamed() {
        let interval = DateInterval(start: .distantPast, end: .now)
        #expect(GravityFormat.dateRange(interval) == "Gesamter Zeitraum")
    }

    @Test func averageOfPoints() {
        let points = [DetailChartPoint(date: .now, value: 2), DetailChartPoint(date: .distantPast, value: 4)]
        #expect(DetailChart.average(of: points) == 3)
        #expect(DetailChart.average(of: []) == nil)
    }
}

struct TimeRangeSplitTests {
    @Test func splitsAndShiftsPreviousPeriod() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 12)) ?? .now
        let day: TimeInterval = 86_400
        let points = [
            DetailChartPoint(date: now, value: 3),
            DetailChartPoint(date: now.addingTimeInterval(-8 * day), value: 2),
            DetailChartPoint(date: now.addingTimeInterval(-20 * day), value: 1),
        ]
        let split = TimeRangeSelection(range: .week).split(points, now: now, calendar: calendar)
        #expect(split.current.count == 1)
        #expect(split.previous.count == 1)
        #expect(split.previous.first?.value == 2)
        #expect(split.previous.first?.date == now.addingTimeInterval(-day))
    }
}

struct BucketTests {
    @Test func sumsPerDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 8)) ?? .now
        let points = [
            DetailChartPoint(date: morning, value: 30),
            DetailChartPoint(date: morning.addingTimeInterval(3_600 * 10), value: 45),
            DetailChartPoint(date: morning.addingTimeInterval(86_400), value: 60),
        ]
        let summed = DetailChartPoint.summed(points, by: .day, calendar: calendar)
        #expect(summed.count == 2)
        #expect(summed.first?.value == 75)
        #expect(summed.first?.date == calendar.startOfDay(for: morning))
    }
}

struct DetailChartValueDomainTests {
    @Test func hugsWeightValuesInsteadOfStartingAtZero() throws {
        let domain = try #require(DetailChart.valueDomain(for: [62.8, 63.0, 63.4]))
        #expect(domain.lowerBound > 60)
        #expect(domain.lowerBound < 62.8)
        #expect(domain.upperBound > 63.4)
        #expect(domain.upperBound < 66)
    }

    @Test func singleValueGetsRoomAround() throws {
        let domain = try #require(DetailChart.valueDomain(for: [63]))
        #expect(domain.lowerBound < 63)
        #expect(domain.upperBound > 63)
    }

    @Test func staysPositiveForSmallValues() throws {
        let domain = try #require(DetailChart.valueDomain(for: [0.2, 4]))
        #expect(domain.lowerBound == 0)
    }

    @Test func emptyHasNoDomain() {
        #expect(DetailChart.valueDomain(for: []) == nil)
    }
}

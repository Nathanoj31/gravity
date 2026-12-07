import Domain
import Foundation
import InsightsEngine
import Testing

struct FitnessMetricsTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    @Test func zonesFollowShareOfMaximum() {
        let zones = HeartRateZones(maximumHeartRate: 200)
        #expect(zones.zone(of: 90) == nil)
        #expect(zones.zone(of: 100) == 1)
        #expect(zones.zone(of: 139) == 2)
        #expect(zones.zone(of: 150) == 3)
        #expect(zones.zone(of: 170) == 4)
        #expect(zones.zone(of: 195) == 5)
    }

    @Test func zoneDurationsCapLongGaps() {
        let zones = HeartRateZones(maximumHeartRate: 200)
        let samples = [
            HealthReading(date: start, value: 130),
            HealthReading(date: start.addingTimeInterval(30), value: 150),
            // Zwei Minuten Lücke: zählt höchstens 60 s.
            HealthReading(date: start.addingTimeInterval(150), value: 150),
        ]
        let durations = zones.durations(samples)
        #expect(durations[1] == 30)
        #expect(durations[2] == 65)
        #expect(HeartRateZones.dominantZone(durations) == 3)
        #expect(HeartRateZones.dominantZone([0, 0, 0, 0, 0]) == nil)
    }

    @Test func maximumUsesAgeOrObservedValue() {
        #expect(HeartRateZones.estimatedMaximum(age: 30, observedMaximum: nil) == 187)
        #expect(HeartRateZones.estimatedMaximum(age: nil, observedMaximum: 192) == 192)
        #expect(HeartRateZones.estimatedMaximum(age: nil, observedMaximum: 150) == 180)
    }

    @Test func ratesVO2MaxByAgeAndSex() {
        #expect(VO2MaxRating.rating(46.2, age: 25, sex: .male) == .aboveAverage)
        #expect(VO2MaxRating.rating(36, age: 25, sex: .male) == .low)
        #expect(VO2MaxRating.rating(46.2, age: 25, sex: .female) == .high)
        #expect(VO2MaxRating.rating(40, age: 45, sex: .male) == .aboveAverage)
    }

    @Test func ratesRestingHeartRateLowerIsBetter() {
        #expect(RestingHeartRateRating.rating(48) == .high)
        #expect(RestingHeartRateRating.rating(65) == .average)
        #expect(RestingHeartRateRating.rating(90) == .low)
        #expect(RestingHeartRateRating.title(.high) == "Sehr gut")
    }

    @Test func cumulativeWeekStopsAtToday() {
        let calendar = Calendar.gravity
        let week = calendar.dateInterval(of: .weekOfYear, for: start)!
        let day = { (offset: Int) in calendar.date(byAdding: .day, value: offset, to: week.start)!.addingTimeInterval(3_600) }
        let entries = [DatedValue(date: day(0), value: 10), DatedValue(date: day(2), value: 5), DatedValue(date: day(5), value: 1)]
        #expect(CumulativeWeek.values(entries, week: week, calendar: calendar) == [10, 10, 15, 15, 15, 16, 16])
        #expect(CumulativeWeek.values(entries, week: week, until: day(3), calendar: calendar) == [10, 10, 15, 15])
    }

    @Test func splitBalanceGroupsMuscles() {
        let balance = SplitBalance(setsPerMuscle: [.chest: 6, .triceps: 2, .lats: 4, .quads: 6, .abs: 2])
        #expect(balance.sets[.push] == 8)
        #expect(balance.sets[.pull] == 4)
        #expect(balance.share(of: .legs) == 0.3)
        #expect(balance.pushPullRatio == 2)
    }
}

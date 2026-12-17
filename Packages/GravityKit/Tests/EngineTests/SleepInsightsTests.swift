import Domain
import Foundation
import InsightsEngine
import Testing

struct SleepInsightsTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }()

    /// Uhrzeit an einem Tag im Dezember 2026.
    private func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? .now
    }

    private func night(day: Int, bedHour: Int, bedMinute: Int = 0, wakeHour: Int, wakeMinute: Int = 0) -> SleepNight {
        let start = date(day: bedHour >= 12 ? day : day + 1, hour: bedHour, minute: bedMinute)
        let end = date(day: day + 1, hour: wakeHour, minute: wakeMinute)
        return SleepNight(start: start, end: end, asleep: end.timeIntervalSince(start))
    }

    @Test func intervalsBecomeNightsWithoutNapsAndOverlaps() {
        let intervals = [
            DateInterval(start: date(day: 1, hour: 23), end: date(day: 2, hour: 3)),
            // Apple Watch und iPhone messen gleichzeitig.
            DateInterval(start: date(day: 2, hour: 2), end: date(day: 2, hour: 4)),
            DateInterval(start: date(day: 2, hour: 4, minute: 30), end: date(day: 2, hour: 7)),
            // Nickerchen am Nachmittag.
            DateInterval(start: date(day: 2, hour: 14), end: date(day: 2, hour: 15)),
            DateInterval(start: date(day: 3, hour: 0, minute: 15), end: date(day: 3, hour: 6, minute: 45)),
        ]
        let nights = SleepNight.nights(from: intervals, calendar: calendar)
        #expect(nights.count == 2)
        #expect(nights[0].start == date(day: 1, hour: 23))
        #expect(nights[0].end == date(day: 2, hour: 7))
        #expect(nights[0].asleep == 7.5 * 3_600)
        #expect(nights[1].start == date(day: 3, hour: 0, minute: 15))
    }

    @Test func wakeUpIsTheEndOfTodaysNight() {
        let intervals = [
            DateInterval(start: date(day: 1, hour: 23), end: date(day: 2, hour: 3)),
            DateInterval(start: date(day: 2, hour: 3, minute: 20), end: date(day: 2, hour: 7, minute: 12)),
        ]
        #expect(SleepNight.wakeUp(from: intervals, now: date(day: 2, hour: 7, minute: 30), calendar: calendar) == date(day: 2, hour: 7, minute: 12))
        // Am Vortag gibt es noch kein Aufwachen von heute.
        #expect(SleepNight.wakeUp(from: intervals, now: date(day: 3, hour: 6), calendar: calendar) == nil)
    }

    @Test func regularityHandlesMidnight() throws {
        let nights = [
            night(day: 1, bedHour: 23, bedMinute: 30, wakeHour: 7),
            night(day: 2, bedHour: 0, bedMinute: 30, wakeHour: 7),
            night(day: 3, bedHour: 23, bedMinute: 30, wakeHour: 7),
            night(day: 4, bedHour: 0, bedMinute: 30, wakeHour: 7),
        ]
        let regularity = try #require(SleepRegularity(nights, calendar: calendar))
        // Einschlafen schwankt um 0:00 jeweils 30 Minuten, Aufwachen gar nicht.
        #expect(regularity.bedtimeDeviation == 30 * 60)
        #expect(regularity.wakeDeviation == 0)
        #expect(regularity.averageBedtime == 12 * 3_600)
        #expect(regularity.rating == .regular)
        #expect(SleepRegularity(Array(nights.prefix(2)), calendar: calendar) == nil)
    }

    @Test func performanceSplitsTrainingsBySleep() {
        let nights = [
            night(day: 1, bedHour: 23, wakeHour: 7),
            night(day: 2, bedHour: 1, wakeHour: 6),
            night(day: 3, bedHour: 22, wakeHour: 6),
            night(day: 4, bedHour: 1, wakeHour: 5),
        ]
        let digests = [
            WorkoutDigest(startedAt: date(day: 2, hour: 18), duration: 3_600, volume: 10_000, workingSets: 20),
            WorkoutDigest(startedAt: date(day: 3, hour: 18), duration: 3_000, volume: 8_000, workingSets: 16),
            WorkoutDigest(startedAt: date(day: 4, hour: 18), duration: 3_600, volume: 12_000, workingSets: 22),
            WorkoutDigest(startedAt: date(day: 5, hour: 18), duration: 3_000, volume: 9_000, workingSets: 18),
            // Ohne Nacht davor zählt das Training nicht.
            WorkoutDigest(startedAt: date(day: 9, hour: 18), duration: 3_000, volume: 1, workingSets: 1),
        ]
        let performance = SleepPerformance(nights: nights, digests: digests, calendar: calendar)
        #expect(performance.rested.trainings == 2)
        #expect(performance.rested.averageVolume == 11_000)
        #expect(performance.short.trainings == 2)
        #expect(performance.short.averageSets == 17)
        #expect(performance.hasEnoughData)
    }
}

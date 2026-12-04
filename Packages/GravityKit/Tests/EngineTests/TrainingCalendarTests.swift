import Foundation
import InsightsEngine
import Testing

struct TrainingCalendarTests {
    private let trainingCalendar = TrainingCalendar()
    private var calendar: Calendar { trainingCalendar.calendar }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    @Test func groupsGymSessionsPerDay() throws {
        let digests = [
            WorkoutDigest(startedAt: try date(2026, 12, 1, hour: 7), duration: 1_800, volume: 4_000, workingSets: 10),
            WorkoutDigest(startedAt: try date(2026, 12, 1, hour: 18), duration: 2_400, volume: 6_000, workingSets: 12),
            WorkoutDigest(startedAt: try date(2026, 12, 3, hour: 18), duration: 6_000, volume: 9_000, workingSets: 20),
        ]
        let days = trainingCalendar.days(from: digests)
        let firstDay = try date(2026, 12, 1)
        let secondDay = try date(2026, 12, 2)
        let thirdDay = try date(2026, 12, 3)
        let first = try #require(days[firstDay])
        #expect(first.sessions == 2)
        #expect(first.duration == 4_200)
        #expect(first.volume == 10_000)
        #expect(first.level == 3)
        #expect(days[thirdDay]?.level == 4)
        #expect(days[secondDay] == nil)
    }

    @Test(arguments: [
        (0, 0.0, 0),
        (1, 0.0, 1),
        (1, 29.0, 1),
        (1, 30.0, 2),
        (1, 60.0, 3),
        (1, 89.0, 3),
        (2, 150.0, 4),
    ])
    func levelFollowsTrainingTime(sessions: Int, minutes: Double, expected: Int) {
        #expect(TrainingDay(sessions: sessions, duration: minutes * 60).level == expected)
    }

    @Test func monthStartsOnMonday() throws {
        // 1. Dezember 2026 ist ein Dienstag.
        let firstOfMonth = try date(2026, 12, 1)
        let weeks = trainingCalendar.monthWeeks(containing: try date(2026, 12, 15))
        #expect(weeks.count == 5)
        #expect(weeks.allSatisfy { week in week.count == 7 })
        #expect(weeks[0][0] == nil)
        #expect(weeks[0][1] == firstOfMonth)
        #expect(weeks.flatMap { $0 }.compactMap { $0 }.count == 31)
    }

    @Test func yearHasWeekColumnsLikeGitHub() throws {
        let newYear = try date(2026, 1, 1)
        let columns = trainingCalendar.yearColumns(containing: try date(2026, 6, 1))
        // 1. Januar 2026 ist ein Donnerstag, 31. Dezember ebenfalls: 53 Spalten.
        #expect(columns.count == 53)
        #expect(columns[0][3] == newYear)
        #expect(columns.flatMap { $0 }.compactMap { $0 }.count == 365)

        let starts = trainingCalendar.monthStarts(in: columns)
        #expect(starts.count == 12)
        #expect(starts.first?.column == 0)
    }

    @Test func intervalsShiftAndCompareWithPreviousPeriod() throws {
        let day = try date(2026, 12, 4, hour: 12)
        let monday = try date(2026, 11, 30)
        let firstOfNovember = try date(2026, 11, 1)
        let yearBefore = try date(2025, 12, 4, hour: 12)
        let week = trainingCalendar.interval(of: .week, containing: day)
        #expect(week.start == monday)
        #expect(trainingCalendar.days(in: week).count == 7)

        let previousMonth = trainingCalendar.previousInterval(of: .month, containing: day)
        #expect(previousMonth.start == firstOfNovember)
        #expect(trainingCalendar.shift(day, scope: .year, by: -1) == yearBefore)
    }
}

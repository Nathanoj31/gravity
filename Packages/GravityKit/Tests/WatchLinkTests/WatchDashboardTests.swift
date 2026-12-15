import Foundation
import Testing
import WatchLink

struct WatchDashboardTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.firstWeekday = 2
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func sample(weekStart: Date) -> WatchDashboard {
        let day = WatchDashboard.PlanDay(
            id: UUID(),
            name: "Pull",
            exercises: [.init(name: "Klimmzüge", sets: "4×6")],
            minutes: 55,
            weekday: "Di"
        )
        return WatchDashboard(
            today: .init(planName: "PPL", day: day, scheduledDate: date(15), days: [day]),
            week: .init(
                streakWeeks: 6,
                parts: [.init(key: "gym", name: "Gym", done: 3, target: 3), .init(key: "gtg", name: "GtG", done: 1, target: 2)],
                isReached: false,
                weekStart: weekStart
            ),
            gym: .init(showsOccupancy: true, clubID: "ettlingen", hours: [.init(day: date(15, hour: 0), opens: 360, closes: 1380)]),
            lastWorkout: .init(
                title: "Push",
                startedAt: date(14, hour: 18),
                minutes: 62,
                score: 81,
                sets: 18,
                volume: 6200,
                records: [.init(exercise: "Bankdrücken", value: "82,5×6")],
                exercises: [.init(exercise: "Bankdrücken", best: "82,5×6", trend: .better)],
                comparedTo: date(10, hour: 18)
            ),
            updatedAt: date(15)
        )
    }

    @Test func dashboardSurvivesTheTripToTheWatch() throws {
        let dashboard = sample(weekStart: date(14, hour: 0))
        let data = try #require(dashboard.encoded())
        #expect(WatchDashboard(data: data) == dashboard)
    }

    @Test func weekCountsCappedPartsAndResetsInANewWeek() {
        let week = sample(weekStart: calendar.startOfDay(for: date(14))).week
        #expect(week.done == 4)
        #expect(week.target == 5)
        #expect(week.current(at: date(16), calendar: calendar) == week)

        let next = week.current(at: date(22), calendar: calendar)
        #expect(next.done == 0)
        #expect(next.streakWeeks == 6)
        #expect(next.parts.map(\.target) == [3, 2])
    }

    @Test func restDayAndDoneTodayFollowTheDate() throws {
        let today = try #require(sample(weekStart: date(14)).today)
        #expect(!today.isRestDay(at: date(15), calendar: calendar))
        #expect(today.isRestDay(at: date(13), calendar: calendar))

        var done = today
        done.doneName = "Pull"
        done.doneDate = date(15, hour: 9)
        #expect(done.doneToday(at: date(15, hour: 20), calendar: calendar) == "Pull")
        #expect(done.doneToday(at: date(16), calendar: calendar) == nil)
    }

    @Test func openingHoursReadAsClockTimes() {
        let hours = WatchDashboard.DayHours(day: date(15, hour: 0), opens: 360, closes: 1380)
        #expect(hours.opensText == "6:00")
        #expect(hours.closesText == "23:00")
        #expect(WatchDashboard.DayHours(day: date(15), opens: 0, closes: 0).isClosed)
    }
}

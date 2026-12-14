import Foundation
import Persistence
import SwiftData
import Testing

/// Feste Wochentage je Plan-Tag (Schema V6, Varianten 1B/2A/3C vom 14.12.2026).
@MainActor
struct PlanScheduleTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }()

    /// Montag, 14. Dezember 2026, 10 Uhr.
    private var monday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10)) ?? .now
    }

    private func day(_ offset: Int, hour: Int = 10) -> Date {
        let start = calendar.date(byAdding: .day, value: offset, to: monday) ?? monday
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: start) ?? start
    }

    /// Hält den Container, sonst setzt SwiftData den Kontext zurück und die Modelle sind unbrauchbar.
    private struct Fixture {
        let container: ModelContainer
        let plans: SwiftDataPlanRepository
        let workouts: SwiftDataWorkoutRepository
        let plan: Plan
    }

    /// PPL mit Push Mo/Fr, Pull Di, Legs Mi.
    private func makePlan() throws -> Fixture {
        let container = try GravityModelContainer.make(.inMemory)
        let plans = SwiftDataPlanRepository(context: container.mainContext)
        let workouts = SwiftDataWorkoutRepository(context: container.mainContext)
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push", "Pull", "Legs"])
        plan.createdAt = day(-30)
        let days = plan.orderedDays
        try plans.setWeekdays([2, 6], of: days[0])
        try plans.setWeekdays([3], of: days[1])
        try plans.setWeekdays([4], of: days[2])
        return Fixture(container: container, plans: plans, workouts: workouts, plan: plan)
    }

    private func train(_ day: PlanDay, at date: Date, workouts: SwiftDataWorkoutRepository) throws {
        let workout = try workouts.createPastWorkout(start: date, end: date.addingTimeInterval(3_600))
        workout.planDay = day
        try workouts.save()
    }

    @Test func storesWeekdaysAndKeepsEachWeekdayOnOneDay() throws {
        let fixture = try makePlan()
        let plans = fixture.plans
        let plan = fixture.plan
        let days = plan.orderedDays
        #expect(days[0].weekdays == [2, 6])
        #expect(days[0].weekdaysRaw == "2,6")
        #expect(plan.hasFixedWeekdays)

        // Montag zu Pull: Push gibt ihn ab.
        try plans.setWeekdays([2, 3], of: days[1])
        #expect(days[0].weekdays == [6])
        #expect(days[1].weekdays == [2, 3])

        for day in days { try plans.setWeekdays([], of: day) }
        #expect(!plan.hasFixedWeekdays)
        #expect(days[0].weekdaysRaw == nil)
    }

    @Test func followsTheCalendarInsteadOfTheOrder() throws {
        let fixture = try makePlan()
        let workouts = fixture.workouts
        let plan = fixture.plan
        let days = plan.orderedDays
        #expect(plan.nextDay(now: day(0), calendar: calendar)?.name == "Push")
        #expect(plan.nextDay(now: day(1), calendar: calendar)?.name == "Pull")

        // Montag trainiert: als Nächstes Pull am Dienstag.
        try train(days[0], at: day(0, hour: 8), workouts: workouts)
        let next = try #require(plan.nextScheduledDay(now: day(0), calendar: calendar))
        #expect(next.day.name == "Pull")
        #expect(calendar.isDate(next.date, inSameDayAs: day(1)))

        // Donnerstag ist frei: Freitag Push.
        let thursday = try #require(plan.nextScheduledDay(now: day(3), calendar: calendar))
        #expect(thursday.day.name == "Push")
        #expect(calendar.isDate(thursday.date, inSameDayAs: day(4)))
    }

    @Test func remembersAMissedDayUntilTheNextTraining() throws {
        let fixture = try makePlan()
        let workouts = fixture.workouts
        let plan = fixture.plan
        let days = plan.orderedDays
        try train(days[0], at: day(-7), workouts: workouts)

        // Montag verpasst, Dienstag offen.
        let missed = try #require(plan.missedScheduledDay(now: day(1), calendar: calendar))
        #expect(missed.day.name == "Push")
        #expect(calendar.isDate(missed.date, inSameDayAs: day(0)))
        let upNext = try #require(UpNextPlanDay.find(in: [plan], now: day(1), calendar: calendar))
        #expect(upNext.day.name == "Pull")
        #expect(upNext.missed?.day.name == "Push")

        // Nach einem Training ist nichts mehr offen.
        try train(days[0], at: day(1, hour: 9), workouts: workouts)
        #expect(plan.missedScheduledDay(now: day(1), calendar: calendar) == nil)
    }

    @Test func withoutWeekdaysTheOrderStays() throws {
        let container = try GravityModelContainer.make(.inMemory)
        let plans = SwiftDataPlanRepository(context: container.mainContext)
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push", "Pull"])
        #expect(plan.nextScheduledDay(now: day(0), calendar: calendar) == nil)
        #expect(plan.missedScheduledDay(now: day(1), calendar: calendar) == nil)
        #expect(UpNextPlanDay.find(in: [plan], now: day(0), calendar: calendar)?.date == nil)
    }
}

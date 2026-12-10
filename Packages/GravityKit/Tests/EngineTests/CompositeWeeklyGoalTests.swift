import Domain
import Foundation
import InsightsEngine
import Testing

/// Zusammengesetztes Wochenziel: Gym voll + Zuhause mindestens 80 % (Jonathans Wahl 6C).
struct CompositeWeeklyGoalTests {
    private let calendar = Calendar.gravity
    /// Montag, 1. Dezember 2025, 18 Uhr.
    private let monday = Date(timeIntervalSince1970: 1_764_612_000)
    private let handstand = GoalActivity.routine(HomeRoutine.handstand.id)
    private let saturday = GoalActivity.routine(HomeRoutine.saturday.id)

    private func day(_ offset: Int) -> Date {
        monday.addingTimeInterval(Double(offset) * 86_400)
    }

    /// 3 Gym + Samstag + 5× Handstand; Zuhause-Regeln gelten seit `since` Wochen vor dem 1.12.
    private func plan(since weeksBefore: Int = 10) -> WeeklyGoalPlan {
        WeeklyGoalPlan(
            rows: [
                .init(activity: .gym, weekdays: [0, 2, 4]),
                .init(activity: saturday, weekdays: [5]),
                .init(activity: handstand, weekdays: [0, 1, 2, 3, 4]),
            ],
            homeRulesSince: calendar.startOfDay(for: day(-7 * weeksBefore))
        )
    }

    private func log(_ entries: [(Int, GoalActivity)]) -> ActivityLog {
        var log = ActivityLog()
        for (offset, activity) in entries {
            log.add(activity, on: day(offset), calendar: calendar)
        }
        return log
    }

    private func weekStart(_ offset: Int = 0) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: day(offset))!.start
    }

    @Test func gymFullAndEightyPercentHomeReachesTheWeek() {
        // 3 Gym, Samstag, 4 von 5 Handstand = 5 von 6 Zuhause (83 %).
        let week = log([(0, .gym), (2, .gym), (4, .gym), (5, saturday), (0, handstand), (1, handstand), (2, handstand), (3, handstand)])
        let progress = WeeklyGoalRule(plan: plan(), calendar: calendar).progress(forWeekStarting: weekStart(), log: week)
        #expect(progress.unitsDone == 8)
        #expect(progress.unitsTarget == 9)
        #expect(progress.isReached)
    }

    @Test func missingGymBreaksTheWeekEvenWithAllHomeUnits() {
        let week = log([(0, .gym), (2, .gym), (5, saturday)] + (0...4).map { ($0, handstand) })
        let progress = WeeklyGoalRule(plan: plan(), calendar: calendar).progress(forWeekStarting: weekStart(), log: week)
        #expect(!progress.isGymReached)
        #expect(!progress.isReached)
    }

    @Test func tooFewHomeUnitsBreakTheWeek() {
        // 3 von 6 Zuhause = 50 %.
        let week = log([(0, .gym), (2, .gym), (4, .gym), (0, handstand), (1, handstand), (2, handstand)])
        let progress = WeeklyGoalRule(plan: plan(), calendar: calendar).progress(forWeekStarting: weekStart(), log: week)
        #expect(progress.isGymReached)
        #expect(!progress.isReached)
        #expect(progress.homeMissingForStreak == 2)
    }

    @Test func surplusHandstandDoesNotReplaceSaturday() {
        let week = log([(0, .gym), (2, .gym), (4, .gym)] + (0...6).map { ($0, handstand) })
        let progress = WeeklyGoalRule(plan: plan(), calendar: calendar).progress(forWeekStarting: weekStart(), log: week)
        #expect(progress.homeDone == 5)
        #expect(progress.isReached) // 5 von 6 = 83 %
    }

    @Test func weeksBeforeTheHomeRulesCountOnlyGym() {
        let rule = WeeklyGoalRule(plan: plan(since: 0), calendar: calendar)
        let lastWeek = log([(-7, .gym), (-5, .gym), (-3, .gym)])
        let progress = rule.progress(forWeekStarting: weekStart(-7), log: lastWeek)
        #expect(!progress.includesHome)
        #expect(progress.isReached)
    }

    @Test func streakCountsReachedWeeksAndRestWeeksBridge() {
        var entries: [(Int, GoalActivity)] = []
        // Woche −2 und Woche −1 erreicht, diese Woche läuft noch.
        for week in [-14, -7] {
            entries += [(week, .gym), (week + 2, .gym), (week + 4, .gym), (week + 5, saturday)]
            entries += (0...4).map { (week + $0, handstand) }
        }
        entries.append((0, .gym))
        let rule = WeeklyGoalRule(plan: plan(), calendar: calendar)
        let result = rule.streaks(log: log(entries), now: day(1))
        #expect(result.current == 2)
        #expect(result.longest == 2)
        #expect(result.thisWeek == 1)

        var withRest = rule
        var rest = PlannedRestDays()
        for offset in -7 ... -1 {
            rest.set(true, on: day(offset), calendar: calendar, now: day(0))
        }
        withRest.restDays = rest
        let bridged = withRest.streaks(log: log(entries.filter { $0.0 < -7 || $0.0 >= 0 }), now: day(1))
        #expect(bridged.current == 1)
    }

    @Test func reachedDayIsTheDayTheWeekMakesIt() {
        let week = log([(0, .gym), (2, .gym), (4, .gym), (5, saturday), (0, handstand), (1, handstand), (2, handstand), (3, handstand)])
        let rule = WeeklyGoalRule(plan: plan(), calendar: calendar)
        let reached = rule.reachedDay(forWeekStarting: weekStart(), log: week)
        #expect(reached.map { calendar.isDate($0, inSameDayAs: day(5)) } == true)
    }
}

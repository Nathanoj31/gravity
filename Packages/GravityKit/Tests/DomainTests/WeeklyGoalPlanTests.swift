import Domain
import Foundation
import Testing

struct WeeklyGoalPlanTests {
    @Test func standardKeepsTheOldGymTargetAndAddsHomeUnits() {
        let plan = WeeklyGoalPlan.standard(gymTarget: 3)
        #expect(plan.gymTarget == 3)
        #expect(plan.target(for: .routine(HomeRoutine.saturday.id)) == 1)
        #expect(plan.target(for: .routine(HomeRoutine.handstand.id)) == 5)
        #expect(plan.target(for: .gtg) == 0)
        #expect(plan.summary == "3 Gym · Samstagseinheit · 5× Handstand")
    }

    @Test func storageRoundTrips() {
        var plan = WeeklyGoalPlan.standard(gymTarget: 2)
        plan.toggle(.gtg, weekday: 2)
        plan.homeShare = 0.7
        let restored = WeeklyGoalPlan(storage: plan.storage)
        #expect(restored == plan)
        #expect(WeeklyGoalPlan(storage: "kaputt", legacyGymTarget: 4).gymTarget == 4)
    }

    @Test func activityKeysAreStable() {
        #expect(GoalActivity.gym.key == "gym")
        #expect(GoalActivity.gtg.key == "gtg")
        #expect(GoalActivity.routine("handstand").key == "routine.handstand")
        #expect(GoalActivity(key: "routine.samstag") == .routine("samstag"))
        #expect(GoalActivity(key: "routine.") == nil)
    }

    @Test func changingHomeTargetsMovesTheStartOfTheHomeRules() {
        let calendar = WeeklyGoalPlan.calendar
        let old = WeeklyGoalPlan.standard(gymTarget: 3, now: Date(timeIntervalSince1970: 1_764_612_000), calendar: calendar)
        let later = Date(timeIntervalSince1970: 1_764_612_000 + 21 * 86_400)
        var gymOnly = old
        gymOnly.toggle(.gym, weekday: 6)
        gymOnly.applyChanges(from: old, now: later, calendar: calendar)
        #expect(gymOnly.homeRulesSince == old.homeRulesSince)

        var moreHandstand = old
        moreHandstand.toggle(.routine(HomeRoutine.handstand.id), weekday: 5)
        moreHandstand.applyChanges(from: old, now: later, calendar: calendar)
        #expect(moreHandstand.homeRulesSince > old.homeRulesSince)
    }

    @Test func activityLogStorageRoundTrips() {
        let calendar = WeeklyGoalPlan.calendar
        let day = Date(timeIntervalSince1970: 1_764_612_000)
        var log = ActivityLog()
        log.add(.gym, on: day, calendar: calendar)
        log.add(.routine("handstand"), on: day, calendar: calendar)
        log.markHomeDay(day.addingTimeInterval(86_400), calendar: calendar)
        let restored = ActivityLog(storage: log.storage(calendar: calendar), calendar: calendar)
        #expect(restored == log)
    }
}

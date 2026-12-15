import Domain
import Foundation
import Testing

struct HomeCalisthenicsTests {
    @Test func onlyGymKeepsGymDaysAndClearsHomeUnits() {
        var plan = WeeklyGoalPlan.standard(gymTarget: 3)
        plan.toggle(.gtg, weekday: 2)
        let gym = plan.onlyGym()
        #expect(gym.gymTarget == 3)
        #expect(gym.activeRows.map(\.activity) == [.gym])
        #expect(gym.summary == "3 Gym")
    }

    @Test func withoutSwitchOnlyGymAndGeneralReminders() {
        #expect(HomeCalisthenics.goalActivities(isEnabled: false) == [.gym])
        #expect(HomeCalisthenics.goalActivities(isEnabled: true) == GoalActivity.all)
        #expect(HomeCalisthenics.reminderKinds(isEnabled: false) == [.creatine, .phoneAway, .protein, .gymHours])
        #expect(HomeCalisthenics.reminderKinds(isEnabled: true) == ReminderKind.allCases)
    }

    @Test func switchIsOffWhenNothingIsStored() throws {
        let defaults = try #require(UserDefaults(suiteName: "HomeCalisthenicsTests"))
        defaults.removePersistentDomain(forName: "HomeCalisthenicsTests")
        #expect(!HomeCalisthenics.isEnabled(in: defaults))
        defaults.set(true, forKey: HomeCalisthenics.enabledKey)
        #expect(HomeCalisthenics.isEnabled(in: defaults))
    }
}

import Foundation

/// Schalter „Calisthenics zuhause“ (Einstellungen › Training und Intro): Zuhause-Vorlagen (Handstand,
/// Samstagseinheit), GtG und die Max-Test-Erinnerung.
///
/// Neue Nutzer starten ohne, damit die App nicht nur zu Jonathans Routine passt. Bestehende Installationen
/// behalten beim Update alles (`SettingsFeature.HomeCalisthenicsSwitch.migrateIfNeeded`).
public enum HomeCalisthenics {
    public static let enabledKey = "training.homeCalisthenics"

    /// Erinnerungen, die nur mit dem Schalter erscheinen.
    public static let reminderKinds: Set<ReminderKind> = [.handstand, .saturdaySession, .gtg, .maxTest]

    public static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: enabledKey)
    }

    /// Bausteine, die das Wochenziel anbietet: ohne Schalter nur Gym.
    public static func goalActivities(isEnabled: Bool) -> [GoalActivity] {
        isEnabled ? GoalActivity.all : [.gym]
    }

    /// Erinnerungen in fester Reihenfolge, ohne Schalter ohne die Calisthenics-Arten.
    public static func reminderKinds(isEnabled: Bool) -> [ReminderKind] {
        ReminderKind.allCases.filter { isEnabled || !reminderKinds.contains($0) }
    }
}

public extension WeeklyGoalPlan {
    /// Derselbe Plan, nur Gym bleibt eingeplant (Schalter „Calisthenics zuhause“ aus).
    func onlyGym() -> WeeklyGoalPlan {
        var plan = self
        for index in plan.rows.indices where !plan.rows[index].activity.isGym {
            plan.rows[index].weekdays = []
        }
        return plan
    }
}

import Domain
import Foundation
import NotificationService

/// Schaltet „Calisthenics zuhause“ (`HomeCalisthenics`) um und räumt dabei auf, was daran hängt.
///
/// Aus: Handstand-, Samstags-, GtG- und Max-Test-Erinnerungen aus, GtG auf Home aus, im Wochenziel nur noch Gym.
/// An: GtG wieder auf Home; Erinnerungen und Wochenziel stellt man selbst ein (Intro oder Einstellungen).
@MainActor
public enum HomeCalisthenicsSwitch {
    public static func set(_ isEnabled: Bool, reminders: ReminderCenter, defaults: UserDefaults = .standard) {
        defaults.set(isEnabled, forKey: HomeCalisthenics.enabledKey)

        var gtg = GtGSettings.load(from: defaults)
        gtg.isEnabled = isEnabled
        gtg.save(to: defaults)

        guard !isEnabled else { return }
        for kind in HomeCalisthenics.reminderKinds where reminders.setting(kind).isEnabled {
            reminders.setEnabled(false, for: kind)
        }
        let plan = WeeklyGoalPlan.load(from: defaults)
        var changed = plan.onlyGym()
        changed.applyChanges(from: plan, now: .now, calendar: WeeklyGoalPlan.calendar)
        changed.save(to: defaults)
    }

    /// Einmalig beim Start: Wer das Intro schon kennt (bestehende Installation), behält alles.
    /// Eine neue Installation startet ohne Calisthenics-Extras.
    public static func migrateIfNeeded(reminders: ReminderCenter, defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: HomeCalisthenics.enabledKey) == nil else { return }
        if defaults.bool(forKey: OnboardingView.completedKey) {
            defaults.set(true, forKey: HomeCalisthenics.enabledKey)
        } else {
            set(false, reminders: reminders, defaults: defaults)
        }
    }
}

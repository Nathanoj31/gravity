import Analytics
import DesignSystem
import Domain
import NotificationService
import SwiftUI

/// Intro-Schritt „Erinnerungen“: je Erinnerung ein Schalter mit Uhrzeit und Tagen.
/// Ohne „Calisthenics zuhause“ fehlen Handstand, Samstagseinheit, GtG und Max-Test.
struct OnboardingReminderList: View {
    let reminders: ReminderCenter
    let isCalisthenicsOn: Bool

    @AppStorage(MaxTestReminder.intervalKey) private var maxTestWeeks = MaxTestReminder.defaultIntervalWeeks

    var body: some View {
        GravityPanel {
            ForEach(HomeCalisthenics.reminderKinds(isEnabled: isCalisthenicsOn), id: \.self) { kind in
                PanelToggleRow(
                    title: kind.title,
                    subtitle: schedule(reminders.setting(kind)),
                    systemImage: kind.symbolName,
                    tint: kind.tint,
                    isOn: Binding(
                        get: { reminders.setting(kind).isEnabled },
                        set: { reminders.setEnabled($0, for: kind) }
                    )
                )
            }
        }
    }

    /// „9:00 · täglich“, „10:00, 13:00 … · Mi, Fr, So“, beim Max-Test „10:00 · alle 5 Wochen“.
    private func schedule(_ setting: ReminderSetting) -> String {
        let times = setting.times.map(\.text).joined(separator: ", ")
        if setting.kind == .maxTest {
            guard maxTestWeeks > 0 else { return String(localized: "Aus") }
            return String(localized: "\(times) · alle \(maxTestWeeks) Wochen")
        }
        if setting.weekdays == ReminderSetting.everyDay {
            return String(localized: "\(times) · täglich")
        }
        let days = GravityFormat.mondayFirstWeekdays
            .filter(setting.weekdays.contains)
            .map(GravityFormat.weekdayShort)
            .joined(separator: ", ")
        return "\(times) · \(days)"
    }
}

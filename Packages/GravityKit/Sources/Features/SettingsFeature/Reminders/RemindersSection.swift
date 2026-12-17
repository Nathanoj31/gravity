import Analytics
import DesignSystem
import Domain
import NotificationService
import SwiftUI

/// Einstellungen → Erinnerungen als Kacheln im Raster (Variante 1D vom 10.12.2026):
/// Symbol und Schalter oben, darunter die Uhrzeit groß und der Name. Antippen öffnet die Details (2B).
/// Ist eine Sache heute schon erledigt, ist die Uhrzeit durchgestrichen und hat einen Haken (5B).
struct RemindersSection: View {
    let reminders: ReminderCenter
    let notifications: any NotificationScheduling

    @AppStorage(MaxTestReminder.intervalKey) private var maxTestWeeks = MaxTestReminder.defaultIntervalWeeks
    @AppStorage(HomeCalisthenics.enabledKey) private var showsCalisthenics = false

    var body: some View {
        TileGrid {
            ForEach(HomeCalisthenics.reminderKinds(isEnabled: showsCalisthenics).map { reminders.setting($0) }) { setting in
                NavigationLink {
                    ReminderDetailView(reminders: reminders, kind: setting.kind)
                } label: {
                    ReminderTile(
                        setting: setting,
                        value: value(for: setting),
                        isDoneToday: setting.isEnabled && reminders.isDoneToday(setting.kind),
                        isOn: Binding(
                            get: { reminders.setting(setting.kind).isEnabled },
                            set: { reminders.setEnabled($0, for: setting.kind) }
                        )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        PanelNote(
            text: String(localized: "Eine Erinnerung kommt nur, wenn die Sache an dem Tag noch nicht erledigt ist.")
                + " " + String(localized: "Sobald du etwas einträgst, entfällt sie für heute."),
            systemImage: "bell.badge"
        )
        .task { await notifications.requestAuthorization() }
    }

    /// Große Angabe der Kachel: Uhrzeit, bei GtG die Anzahl, beim Max-Test der Rhythmus.
    private func value(for setting: ReminderSetting) -> String {
        if setting.usesWakeAnchor, let anchor = setting.wakeAnchor {
            return String(localized: "☀︎ +\(anchor.offsetMinutes)′")
        }
        switch setting.kind {
        case .gtg:
            return "\(setting.times.count)×"
        case .maxTest:
            guard maxTestWeeks > 0 else { return String(localized: "Aus") }
            return String(localized: "\(maxTestWeeks) Wo.")
        case .saturdaySession where setting.weekdays == [7]:
            return String(localized: "Sa \(setting.times[0].text)")
        default:
            return setting.times[0].text
        }
    }
}

/// Eine Kachel der Übersicht.
private struct ReminderTile: View {
    let setting: ReminderSetting
    let value: String
    let isDoneToday: Bool
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .top) {
                PanelIcon(systemImage: setting.kind.symbolName, tint: setting.kind.tint)
                Spacer(minLength: GravitySpacing.xSmall)
                Toggle(setting.kind.title, isOn: $isOn)
                    .labelsHidden()
                    .scaleEffect(0.85, anchor: .topTrailing)
            }
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xxSmall) {
                Text(value)
                    .font(.gravity(.title, weight: .semibold))
                    .monospacedDigit()
                    .strikethrough(isDoneToday, color: GravityColor.textTertiary)
                    .foregroundStyle(isDoneToday ? GravityColor.textTertiary : GravityColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if isDoneToday {
                    Image(systemName: "checkmark")
                        .font(.gravity(.footnote, weight: .bold))
                        .foregroundStyle(GravityColor.Status.success)
                        .accessibilityLabel(Text("Heute erledigt"))
                }
            }
            Text(setting.kind.title)
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(GravitySpacing.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
        .opacity(isOn ? 1 : 0.5)
        .contentShape(.rect)
    }
}

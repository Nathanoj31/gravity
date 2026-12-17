import Analytics
import DesignSystem
import Domain
import NotificationService
import SwiftUI

/// Eine Erinnerung einstellen (Variante 2B vom 10.12.2026): Uhrzeiten als Kapseln, „+“ fügt bei GtG eine hinzu,
/// darunter die Wochentage als Kreise und ein Satz, wann die Erinnerung entfällt.
struct ReminderDetailView: View {
    let reminders: ReminderCenter
    let kind: ReminderKind

    @State private var editedTime: EditedTime?
    @AppStorage(MaxTestReminder.intervalKey) private var maxTestWeeks = MaxTestReminder.defaultIntervalWeeks

    var body: some View {
        DetailScreen(kind.title) {
            GravityPanel {
                PanelToggleRow(
                    title: String(localized: "Erinnerung"),
                    systemImage: kind.symbolName,
                    tint: kind.tint,
                    isOn: Binding(get: { setting.isEnabled }, set: { reminders.setEnabled($0, for: kind) })
                )
            }
            GravityPanel(kind.allowsMultipleTimes ? String(localized: "Uhrzeiten") : String(localized: "Uhrzeit"), footer: wakeFooter) {
                if kind.supportsWakeAnchor {
                    Picker(String(localized: "Zeitpunkt"), selection: wakeModeBinding) {
                        Text("Uhrzeit").tag(false)
                        Text("Nach dem Aufwachen").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, GravitySpacing.xSmall)
                }
                if setting.usesWakeAnchor, let anchor = setting.wakeAnchor {
                    wakeRows(anchor)
                } else {
                    times
                        .padding(.vertical, GravitySpacing.xSmall)
                }
            }
            if kind.usesWeekdays {
                GravityPanel(String(localized: "Tage")) {
                    WeekdayCircles(selection: Binding(get: { setting.weekdays }, set: { days in edit { $0.weekdays = days } }))
                        .padding(.vertical, GravitySpacing.xSmall)
                }
            } else {
                GravityPanel(String(localized: "Rhythmus")) {
                    PanelPickerRow(title: String(localized: "Alle"), systemImage: "calendar", tint: kind.tint, selection: $maxTestWeeks) {
                        ForEach(MaxTestReminder.options.filter { $0 > 0 }, id: \.self) { weeks in
                            Text(GravityFormat.count(weeks, String(localized: "Woche"), String(localized: "Wochen"))).tag(weeks)
                        }
                    }
                }
            }
            PanelNote(text: kind.ruleText, systemImage: "checkmark.circle")
        }
        .panelIconStyle(.tinted)
        .sheet(item: $editedTime) { edited in
            ReminderTimeSheet(
                time: edited.time,
                canDelete: kind.allowsMultipleTimes && setting.times.count > 1
            ) { newTime in
                if edited.isWakeLatest {
                    edit { $0.wakeAnchor?.latest = newTime }
                    return
                }
                var times = setting.times
                if let index = edited.index { times[index] = newTime } else { times.append(newTime) }
                edit { $0.setTimes(times) }
            } onDelete: {
                guard let index = edited.index else { return }
                var times = setting.times
                times.remove(at: index)
                edit { $0.setTimes(times) }
            }
            .presentationDetents([.height(340)])
            .gravitySheet()
        }
    }

    private var setting: ReminderSetting {
        reminders.setting(kind)
    }

    // MARK: - Nach dem Aufwachen (Variante 6A)

    private var wakeModeBinding: Binding<Bool> {
        Binding(
            get: { setting.usesWakeAnchor },
            set: { isOn in
                edit { setting in
                    // Ersatz-Uhrzeit startet bei der bisherigen festen Uhrzeit, mindestens aber 30 Min. Puffer.
                    setting.wakeAnchor = isOn ? WakeAnchor(offsetMinutes: 30, latest: setting.times.first ?? ReminderTime(10)) : nil
                }
            }
        )
    }

    @ViewBuilder
    private func wakeRows(_ anchor: WakeAnchor) -> some View {
        PanelStepperRow(
            title: String(localized: "Abstand zum Aufwachen"),
            systemImage: "sunrise.fill",
            tint: kind.tint,
            value: Binding(get: { anchor.offsetMinutes }, set: { minutes in edit { $0.wakeAnchor?.offsetMinutes = minutes } }),
            range: 0...WakeAnchor.maximumOffset,
            step: WakeAnchor.step
        ) { minutes in
            minutes == 0 ? String(localized: "Direkt nach dem Aufwachen") : String(localized: "\(minutes) Min. danach")
        }
        PanelItem(
            String(localized: "Spätestens um"),
            subtitle: String(localized: "Gilt, wenn bis dahin kein Aufwachen erkannt wurde"),
            systemImage: "clock",
            tint: kind.tint
        ) {
            Button {
                editedTime = EditedTime(index: nil, time: anchor.latest, isWakeLatest: true)
            } label: {
                Text(anchor.latest.text)
                    .font(.gravity(.headline))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(minHeight: 36)
                    .outlineBackground(.rect(cornerRadius: 10, style: .continuous))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Uhrzeit ändern"))
        }
    }

    /// „Heute: aufgewacht 7:12 → Erinnerung 7:42“ bzw. Hinweis auf die Schlafdaten.
    private var wakeFooter: String? {
        guard setting.usesWakeAnchor else { return nil }
        let time = reminders.times(of: kind, on: .now).first?.formatted(date: .omitted, time: .shortened)
        if let wake = reminders.context.wake, Calendar.current.isDateInToday(wake.wokeAt), let time {
            let woke = wake.wokeAt.formatted(date: .omitted, time: .shortened)
            return String(localized: "Heute: aufgewacht \(woke) → Erinnerung \(time).")
        }
        return String(localized: "Das Aufwachen kommt aus den Schlafdaten deiner Apple Watch in Apple Health. ")
            + String(localized: "Heute noch keins erkannt, die Erinnerung kommt spätestens um \(setting.wakeAnchor?.latest.text ?? "").")
    }

    private var times: some View {
        // Kapseln umbrechen, falls viele Uhrzeiten nicht in eine Zeile passen.
        FlowLayout(spacing: GravitySpacing.xSmall) {
            ForEach(Array(setting.times.enumerated()), id: \.offset) { index, time in
                Button {
                    editedTime = EditedTime(index: index, time: time)
                } label: {
                    Text(time.text)
                        .font(.gravity(.headline))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                        .padding(.horizontal, GravitySpacing.small)
                        .frame(minHeight: 40)
                        .outlineBackground(.rect(cornerRadius: 10, style: .continuous))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Uhrzeit ändern"))
            }
            if kind.allowsMultipleTimes {
                Button {
                    let last = setting.times.last ?? ReminderTime(10)
                    editedTime = EditedTime(index: nil, time: ReminderTime(min(last.hour + 3, 23), last.minute))
                } label: {
                    Image(systemName: "plus")
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.textPrimary)
                        .frame(width: 40, height: 40)
                        .outlineBackground(.circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Uhrzeit hinzufügen"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Ändert die Einstellung und speichert sie; das Center plant danach neu.
    private func edit(_ change: (inout ReminderSetting) -> Void) {
        var copy = setting
        change(&copy)
        reminders.update(copy)
    }
}

/// Uhrzeit, die gerade bearbeitet wird; `index == nil` für eine neue. `isWakeLatest`: die späteste Uhrzeit
/// bei „nach dem Aufwachen“.
private struct EditedTime: Identifiable {
    let index: Int?
    let time: ReminderTime
    var isWakeLatest = false

    var id: String { "\(index ?? -1)-\(time.minutesOfDay)-\(isWakeLatest)" }
}

/// Blatt mit Zeitrad zum Ändern einer Uhrzeit.
private struct ReminderTimeSheet: View {
    let canDelete: Bool
    let onSave: (ReminderTime) -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var date: Date

    init(time: ReminderTime, canDelete: Bool, onSave: @escaping (ReminderTime) -> Void, onDelete: @escaping () -> Void) {
        self.canDelete = canDelete
        self.onSave = onSave
        self.onDelete = onDelete
        _date = State(initialValue: time.date(on: .now, calendar: .current) ?? .now)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.medium) {
                DatePicker("Uhrzeit", selection: $date, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                if canDelete {
                    Button(String(localized: "Uhrzeit entfernen"), role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                    .font(.gravity(.subheadline, weight: .semibold))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .toolbar {
                CloseToolbarItem { dismiss() }
                ConfirmToolbarItem {
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                    onSave(ReminderTime(parts.hour ?? 0, parts.minute ?? 0))
                    dismiss()
                }
            }
        }
    }
}

extension ReminderKind {
    /// Wann die Erinnerung entfällt, in einem Satz.
    var ruleText: String {
        switch self {
        case .handstand:
            String(localized: "Kommt nur, wenn du heute noch keinen Handstand eingetragen hast.")
        case .gtg:
            String(localized: "Ein Satz streicht die nächste Erinnerung. Hast du dein Tagesziel erreicht, entfallen alle restlichen.")
        case .creatine:
            String(localized: "Kommt nur, wenn du Creatin heute noch nicht abgehakt hast. Abhaken geht auf Home oder direkt in der Mitteilung.")
        case .phoneAway:
            String(localized: "Kommt nur, wenn du es heute noch nicht abgehakt hast.")
        case .maxTest:
            String(localized: "Kommt an dem Tag, an dem dein nächster Max-Test fällig ist, gerechnet ab dem letzten Test.")
        case .saturdaySession:
            String(localized: "Kommt nur, wenn du die Samstagseinheit heute noch nicht eingetragen hast.")
        case .protein:
            String(localized: "Kommt nur, wenn du laut Apple Health unter ca. 70 % deines Protein-Ziels liegst.")
        case .gymHours:
            String(localized: "Kommt am Abend vorher, wenn das Gym an einem Trainingstag früher schließt als sonst, z. B. an Heiligabend.")
                + " " + String(localized: "Die Zeiten kommen von der Clubseite.")
        }
    }
}

import Analytics
import DesignSystem
import SwiftUI
import WorkoutSession

/// Ablauf im Training: Wochenziel, Wochen-Rückblick, Spindnummer, Aufwärmsätze, Display, Haptik.
struct WorkoutPreferencesSection: View {
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(WeekStorySettings.isReminderEnabledKey) private var isWeekStoryReminderOn = true
    @AppStorage(WorkoutPreferences.asksForLockerKey) private var asksForLocker = true
    @AppStorage(WorkoutPreferences.keepsScreenAwakeKey) private var keepsScreenAwake = false
    @AppStorage(WorkoutPreferences.setInputModeKey) private var setInputMode = SetInputMode.keypad
    @AppStorage(WorkoutPreferences.keypadStyleKey) private var keypadStyle = SetKeypadStyle.steps
    @AppStorage(WorkoutPreferences.addsWarmupsKey) private var addsWarmups = true
    @AppStorage(WorkoutPreferences.showsSetComparisonKey) private var showsSetComparison = true
    @AppStorage(GravityHaptic.isEnabledKey) private var isHapticsEnabled = true

    var body: some View {
        GravityPanel {
            PanelPickerRow(
                title: "Satz-Eingabe",
                systemImage: "hand.tap.fill",
                tint: GravityColor.accent,
                selection: $setInputMode
            ) {
                ForEach(SetInputMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            PanelPickerRow(
                title: "Eingabe-Blatt",
                systemImage: "square.grid.3x3.fill",
                tint: GravityColor.accent,
                selection: $keypadStyle
            ) {
                ForEach(SetKeypadStyle.allCases, id: \.self) { style in
                    Text(style.title).tag(style)
                }
            }
            PanelStepperRow(
                title: "Wochenziel",
                systemImage: "target",
                tint: GravityColor.Data.strength,
                value: $weeklyTarget,
                range: 1...7,
                step: 1
            ) { $0 == 1 ? "1 Trainingstag pro Woche" : "\($0) Trainingstage pro Woche" }
            PanelToggleRow(
                title: "Wochen-Rückblick am Sonntag",
                subtitle: "Mitteilung um \(WeekStorySettings.reminderHour) Uhr mit deiner Woche als Story",
                systemImage: "play.rectangle.on.rectangle.fill",
                tint: GravityColor.Data.records,
                isOn: $isWeekStoryReminderOn
            )
            PanelToggleRow(
                title: "Spindnummer abfragen",
                subtitle: "Beim Start im Vollbild, beim Beenden als Erinnerung",
                systemImage: "lock.fill",
                tint: GravityColor.warning,
                isOn: $asksForLocker
            )
            PanelToggleRow(
                title: "Aufwärmsätze vorschlagen",
                subtitle: "1–2 Sätze vor der ersten Übung je Muskel, zählen nicht in die Statistik",
                systemImage: "flame.fill",
                tint: GravityColor.accent,
                isOn: $addsWarmups
            )
            PanelToggleRow(
                title: "Vergleich zum letzten Mal",
                subtitle: "Unter dem aktuellen Satz klein, z. B. „Letztes Mal 80 kg × 8 · +2,5 kg“",
                systemImage: "arrow.up.arrow.down",
                tint: GravityColor.Data.comparison,
                isOn: $showsSetComparison
            )
            PanelToggleRow(
                title: "Display anlassen",
                subtitle: "iPhone sperrt sich im Training nicht von selbst",
                systemImage: "sun.max.fill",
                tint: GravityColor.strength,
                isOn: $keepsScreenAwake
            )
            PanelToggleRow(
                title: "Haptisches Feedback",
                subtitle: "Vibration bei Satz, Pausenende und Bestleistung",
                systemImage: "iphone.radiowaves.left.and.right",
                tint: GravityColor.body,
                isOn: $isHapticsEnabled
            )
        }
    }
}

/// Lädt die gemeinsamen `TrainingSettings`, speichert jede Änderung und gibt sie an das laufende Training weiter.
/// Pausen und Plattenrechner sind eigene Seiten, teilen sich aber diesen Speicher (SE-03).
private struct TrainingSettingsEditor<Content: View>: View {
    let session: WorkoutSessionController
    @ViewBuilder let content: (Binding<TrainingSettings>) -> Content
    @State private var settings = TrainingSettings.load()

    var body: some View {
        content($settings)
            .onAppear { settings = TrainingSettings.load() }
            .onChange(of: settings) { _, newValue in
                newValue.save()
                session.apply(newValue)
            }
    }
}

/// Standard-Pausen je Übungsart (SE-03).
struct RestSettingsSection: View {
    let session: WorkoutSessionController

    var body: some View {
        TrainingSettingsEditor(session: session) { $settings in
            GravityPanel(
                "Standard-Pausen",
                footer: """
                    Gilt, wenn an der Übung oder im Plan keine eigene Pause hinterlegt ist. Nach schweren Sätzen \
                    (Grundübung bis 5 Wdh. oder bis zum Versagen) kommen 30 s dazu, außer die Pause steht fest im Plan.
                    """
            ) {
                restRow("Schwere Grundübungen", tint: GravityColor.accent, value: $settings.heavyCompoundRestSeconds)
                restRow("Grundübungen", tint: GravityColor.strength, value: $settings.compoundRestSeconds)
                restRow("Isolationsübungen", tint: GravityColor.warning, value: $settings.isolationRestSeconds)
            }
        }
    }

    private func restRow(_ title: String, tint: Color, value: Binding<Int>) -> some View {
        PanelStepperRow(
            title: title,
            systemImage: "timer",
            tint: tint,
            value: value,
            range: 15...600,
            step: 15
        ) { GravityFormat.clock(TimeInterval($0)) }
    }
}

/// Stange und verfügbare Hantelscheiben für den Plattenrechner (SE-03).
struct PlateSettingsSection: View {
    let session: WorkoutSessionController

    var body: some View {
        TrainingSettingsEditor(session: session) { $settings in
            GravityPanel(footer: "Der Plattenrechner im Training rechnet nur mit Scheiben, die du hier als vorhanden markierst.") {
                PanelStepperRow(
                    title: "Langhantelstange",
                    systemImage: "minus",
                    tint: GravityColor.textSecondary,
                    value: $settings.barWeight,
                    range: 5...30,
                    step: 2.5
                ) { GravityFormat.weight($0) }
                PanelLinkRow(
                    title: "Hantelscheiben",
                    subtitle: Self.platesSummary(settings.plates),
                    systemImage: "circle.circle.fill",
                    tint: GravityColor.body
                ) {
                    PlatesEditor(plates: $settings.plates)
                }
            }
        }
    }

    private static func platesSummary(_ plates: [TrainingSettings.Plate]) -> String {
        let available = plates.filter { $0.pairs > 0 }.count
        return "\(available) von \(plates.count) Größen verfügbar"
    }
}

/// Anzahl der Scheibenpaare je Größe; 0 blendet eine Größe im Plattenrechner aus.
private struct PlatesEditor: View {
    @Binding var plates: [TrainingSettings.Plate]

    var body: some View {
        DetailScreen("Hantelscheiben") {
            GravityPanel(footer: "Ein Paar heißt je eine Scheibe pro Seite.") {
                ForEach($plates) { $plate in
                    PanelStepperRow(
                        title: GravityFormat.weight(plate.weight),
                        systemImage: "circle.circle.fill",
                        tint: plate.pairs == 0 ? GravityColor.textTertiary : GravityColor.body,
                        value: $plate.pairs,
                        range: 0...10,
                        step: 1
                    ) { $0 == 0 ? "Nicht vorhanden" : "\($0) Paare" }
                }
            }
        }
    }
}

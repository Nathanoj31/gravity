import Analytics
import DesignSystem
import Domain
import NotificationService
import SwiftUI
import WorkoutSession

/// Ablauf im Training: Wochenziel, Wochen-Rückblick, Spindnummer, Aufwärmsätze, Display, Haptik.
struct WorkoutPreferencesSection: View {
    let reminders: ReminderCenter

    @AppStorage(HomeCalisthenics.enabledKey) private var isCalisthenicsOn = false
    @AppStorage(WeeklyGoalPlan.storageKey) private var goalStorage = ""
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(WeekStorySettings.isReminderEnabledKey) private var isWeekStoryReminderOn = true
    @AppStorage(WorkoutPreferences.asksForLockerKey) private var asksForLocker = true
    @AppStorage(WorkoutPreferences.keepsScreenAwakeKey) private var keepsScreenAwake = false
    @AppStorage(WorkoutPreferences.setInputModeKey) private var setInputMode = SetInputMode.keypad
    @AppStorage(WorkoutPreferences.keypadStyleKey) private var keypadStyle = SetKeypadStyle.steps
    @AppStorage(WorkoutPreferences.addsWarmupsKey) private var addsWarmups = true
    @AppStorage(WorkoutPreferences.showsSetComparisonKey) private var showsSetComparison = true
    @AppStorage(WorkoutPreferences.opensInputAfterRestKey) private var opensInputAfterRest = true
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
            PanelLinkRow(
                title: "Wochenziel",
                subtitle: WeeklyGoalPlan(storage: goalStorage, legacyGymTarget: weeklyTarget).summary,
                systemImage: "target",
                tint: GravityColor.Data.strength
            ) {
                WeeklyGoalEditorScreen()
            }
            PanelToggleRow(
                title: "Calisthenics zuhause",
                subtitle: "Handstand, Samstagseinheit, GtG und Max-Test im Training-Tab, Wochenziel und bei den Erinnerungen",
                systemImage: "figure.gymnastics",
                tint: GravityColor.Data.home,
                isOn: Binding(
                    get: { isCalisthenicsOn },
                    set: { HomeCalisthenicsSwitch.set($0, reminders: reminders) }
                )
            )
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
                title: "Eingabe nach der Pause öffnen",
                subtitle: "Nächster Satz mit Vorschlag, zum Prüfen vor dem Satz",
                systemImage: "keyboard.fill",
                tint: GravityColor.accent,
                isOn: $opensInputAfterRest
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
            GravityPanel {
                PanelStepperRow(
                    title: "Langhantelstange",
                    systemImage: "minus",
                    tint: GravityColor.textSecondary,
                    value: $settings.barWeight,
                    range: 5...30,
                    step: 2.5
                ) { GravityFormat.weight($0) }
            }
            GravityPanel(
                "Vorhandene Scheiben",
                footer: """
                    Antippen schaltet eine Größe an oder aus, lange drücken legt die Anzahl der Paare fest. \
                    Der Plattenrechner im Training rechnet nur mit vorhandenen Scheiben.
                    """
            ) {
                PlateAvailabilityGrid(plates: $settings.plates)
            }
        }
    }
}

/// Scheiben als runde Kreise (Variante 17A vom 09.12.2026): Antippen = an/aus, lange drücken = Anzahl Paare.
private struct PlateAvailabilityGrid: View {
    @Binding var plates: [TrainingSettings.Plate]

    /// Paare, die eine wieder eingeschaltete Größe bekommt.
    private static let defaultPairs = 2

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: GravitySpacing.small)], spacing: GravitySpacing.medium) {
            ForEach($plates) { $plate in
                Button {
                    plate.pairs = plate.pairs == 0 ? Self.defaultPairs : 0
                } label: {
                    VStack(spacing: GravitySpacing.xxSmall) {
                        PlateDisc(weight: plate.weight, isAvailable: plate.pairs > 0, size: 52)
                        Text(plate.pairs == 0 ? String(localized: "aus") : "\(plate.pairs)×")
                            .font(.gravity(.caption, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(plate.pairs == 0 ? GravityColor.textTertiary : GravityColor.textSecondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    ForEach(0...10, id: \.self) { pairs in
                        Button(pairs == 0 ? "Nicht vorhanden" : GravityFormat.count(pairs, "Paar", "Paare")) {
                            plate.pairs = pairs
                        }
                    }
                }
                .accessibilityLabel(Text(GravityFormat.weight(plate.weight)))
                .accessibilityValue(Text(plate.pairs == 0 ? "Nicht vorhanden" : GravityFormat.count(plate.pairs, "Paar", "Paare")))
            }
        }
        .padding(.vertical, GravitySpacing.small)
        .gravityHaptic(.selection, trigger: plates)
    }
}

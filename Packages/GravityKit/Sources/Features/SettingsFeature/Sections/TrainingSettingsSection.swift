import Analytics
import DesignSystem
import SwiftUI
import WorkoutSession

/// Ablauf im Training: Wochenziel, Spindnummer, Display, Haptik.
struct WorkoutPreferencesSection: View {
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(WorkoutPreferences.asksForLockerKey) private var asksForLocker = true
    @AppStorage(WorkoutPreferences.keepsScreenAwakeKey) private var keepsScreenAwake = false
    @AppStorage(GravityHaptic.isEnabledKey) private var isHapticsEnabled = true

    var body: some View {
        SettingsGroup("Training") {
            SettingsStepperRow(
                title: "Wochenziel",
                systemImage: "target",
                tint: GravityColor.accent,
                value: $weeklyTarget,
                range: 1...7,
                step: 1
            ) { "\($0) Trainings pro Woche" }
            SettingsToggleRow(
                title: "Spindnummer abfragen",
                subtitle: "Beim Start im Vollbild, beim Beenden als Erinnerung",
                systemImage: "lock.fill",
                tint: GravityColor.warning,
                isOn: $asksForLocker
            )
            SettingsToggleRow(
                title: "Display anlassen",
                subtitle: "iPhone sperrt sich im Training nicht von selbst",
                systemImage: "sun.max.fill",
                tint: GravityColor.strength,
                isOn: $keepsScreenAwake
            )
            SettingsToggleRow(
                title: "Haptisches Feedback",
                subtitle: "Vibration bei Satz, Pausenende und Bestleistung",
                systemImage: "iphone.radiowaves.left.and.right",
                tint: GravityColor.body,
                isOn: $isHapticsEnabled
            )
        }
    }
}

/// Standard-Pausen, Stange und verfügbare Hantelscheiben (SE-03).
struct TrainingSettingsSection: View {
    let session: WorkoutSessionController
    @State private var settings = TrainingSettings.load()

    var body: some View {
        VStack(spacing: GravitySpacing.large) {
            SettingsGroup("Standard-Pausen", footer: "Gilt, wenn an der Übung oder im Plan keine eigene Pause hinterlegt ist.") {
                restRow("Schwere Grundübungen", tint: GravityColor.accent, value: $settings.heavyCompoundRestSeconds)
                restRow("Grundübungen", tint: GravityColor.strength, value: $settings.compoundRestSeconds)
                restRow("Isolationsübungen", tint: GravityColor.warning, value: $settings.isolationRestSeconds)
            }

            SettingsGroup("Plattenrechner") {
                SettingsStepperRow(
                    title: "Langhantelstange",
                    systemImage: "minus",
                    tint: GravityColor.textSecondary,
                    value: $settings.barWeight,
                    range: 5...30,
                    step: 2.5
                ) { GravityFormat.weight($0) }
                SettingsLinkRow(
                    title: "Hantelscheiben",
                    subtitle: platesSummary,
                    systemImage: "circle.circle.fill",
                    tint: GravityColor.body
                ) {
                    PlatesEditor(plates: $settings.plates)
                }
            }
        }
        .onChange(of: settings) { _, newValue in
            newValue.save()
            session.apply(newValue)
        }
    }

    private var platesSummary: String {
        let available = settings.plates.filter { $0.pairs > 0 }.count
        return "\(available) von \(settings.plates.count) Größen verfügbar"
    }

    private func restRow(_ title: String, tint: Color, value: Binding<Int>) -> some View {
        SettingsStepperRow(
            title: title,
            systemImage: "timer",
            tint: tint,
            value: value,
            range: 15...600,
            step: 15
        ) { GravityFormat.clock(TimeInterval($0)) }
    }
}

/// Anzahl der Scheibenpaare je Größe; 0 blendet eine Größe im Plattenrechner aus.
private struct PlatesEditor: View {
    @Binding var plates: [TrainingSettings.Plate]

    var body: some View {
        ScrollView {
            SettingsGroup(footer: "Ein Paar heißt je eine Scheibe pro Seite.") {
                ForEach($plates) { $plate in
                    SettingsStepperRow(
                        title: GravityFormat.weight(plate.weight),
                        systemImage: "circle.circle.fill",
                        tint: plate.pairs == 0 ? GravityColor.textTertiary : GravityColor.body,
                        value: $plate.pairs,
                        range: 0...10,
                        step: 1
                    ) { $0 == 0 ? "Nicht vorhanden" : "\($0) Paare" }
                }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
        .background(GravityColor.background)
        .navigationTitle("Hantelscheiben")
    }
}

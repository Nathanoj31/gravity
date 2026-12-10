import DesignSystem
import Domain
import HealthService
import SwiftUI

/// Abgleich mit Apple Health in den Einstellungen (DA-02, DA-03).
struct HealthSection: View {
    let health: HealthSyncManager

    @AppStorage(NutritionGoals.proteinGoalKey) private var proteinGoal = NutritionGoals.defaultProteinGoal
    @AppStorage(NutritionGoals.energyGoalKey) private var energyGoal = NutritionGoals.defaultEnergyGoal

    var body: some View {
        connection
        if health.isAvailable, health.isEnabled {
            GravityPanel(
                "Tagesziele",
                footer: "Für die Kachel „Ernährung“ auf Home. Protein und Kalorien trägst du in einer Ernährungs-App ein, die nach Health schreibt."
            ) {
                PanelStepperRow(
                    title: "Protein",
                    systemImage: "fork.knife",
                    tint: GravityColor.Data.protein,
                    value: $proteinGoal,
                    range: 40...300,
                    step: 5
                ) { "\($0) g pro Tag" }
                PanelStepperRow(
                    title: "Kalorien",
                    systemImage: "flame.fill",
                    tint: GravityColor.Data.energy,
                    value: $energyGoal,
                    range: 1_200...5_000,
                    step: 50
                ) { "\(GravityFormat.number(Double($0), maxFractionDigits: 0)) kcal pro Tag" }
            }
        }
    }

    private var connection: some View {
        GravityPanel(
            footer: """
            Gravity schreibt Trainings, Körpergewicht, Körperfett und Taillenumfang nach Health und liest \
            Körpergewicht anderer Apps (z. B. einer Waage), Herzfrequenz und Energie während deiner Trainings, \
            VO₂max, Ruhepuls, Alter und Geschlecht für „Herz & Fitness“ sowie Protein, Kalorien und Schlaf \
            für „Ernährung & Schlaf“. \
            Was Gravity darf, legst du in der Health-App fest.
            """
        ) {
            if health.isAvailable {
                PanelToggleRow(
                    title: "Mit Apple Health abgleichen",
                    systemImage: "heart.fill",
                    tint: Color(hex: 0xFF375F),
                    isOn: enabledBinding
                )
                if health.isEnabled {
                    PanelButtonRow(
                        title: "Jetzt abgleichen",
                        subtitle: syncSubtitle,
                        systemImage: "arrow.triangle.2.circlepath",
                        tint: GravityColor.recovery,
                        isWorking: health.isSyncing
                    ) {
                        Task { await health.sync() }
                    }
                }
                HealthImportButton(health: health)
                if let error = health.lastError {
                    PanelNote(text: error, systemImage: "exclamationmark.triangle", color: GravityColor.warning)
                }
            } else {
                PanelNote(text: "Apple Health ist auf diesem Gerät nicht verfügbar.")
            }
        }
    }

    /// „Zuletzt vor 5 Minuten · 2 offen“.
    private var syncSubtitle: String? {
        var parts: [String] = []
        if let lastSync = health.lastSync {
            parts.append("Zuletzt " + lastSync.formatted(.relative(presentation: .named).locale(GravityFormat.locale)))
        }
        let pending = health.pendingCount()
        if pending > 0 {
            parts.append("\(pending) offen")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var enabledBinding: Binding<Bool> {
        Binding {
            health.isEnabled
        } set: { isOn in
            if isOn {
                Task { await health.enable() }
            } else {
                health.disable()
            }
        }
    }
}

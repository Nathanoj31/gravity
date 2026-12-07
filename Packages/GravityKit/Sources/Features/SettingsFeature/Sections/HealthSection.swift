import DesignSystem
import HealthService
import SwiftUI

/// Abgleich mit Apple Health in den Einstellungen (DA-02, DA-03).
struct HealthSection: View {
    let health: HealthSyncManager

    var body: some View {
        GravityPanel(
            footer: """
            Gravity schreibt Trainings, Körpergewicht, Körperfett und Taillenumfang nach Health und liest \
            Körpergewicht anderer Apps (z. B. einer Waage), Herzfrequenz und Energie während deiner Trainings sowie \
            VO₂max, Ruhepuls, Alter und Geschlecht für „Herz & Fitness“. \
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

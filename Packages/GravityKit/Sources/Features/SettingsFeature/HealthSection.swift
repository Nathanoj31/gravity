import DesignSystem
import HealthService
import SwiftUI

/// Abgleich mit Apple Health in den Einstellungen (DA-02, DA-03).
struct HealthSection: View {
    let health: HealthSyncManager

    var body: some View {
        Section {
            if health.isAvailable {
                Toggle("Mit Apple Health abgleichen", isOn: enabledBinding)
                HealthImportButton(health: health)
                if health.isEnabled {
                    Button {
                        Task { await health.sync() }
                    } label: {
                        HStack {
                            Label("Jetzt abgleichen", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if health.isSyncing {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(health.isSyncing)
                    if let lastSync = health.lastSync {
                        LabeledContent("Zuletzt", value: lastSync.formatted(.relative(presentation: .named).locale(GravityFormat.locale)))
                    }
                    let pending = health.pendingCount()
                    if pending > 0 {
                        LabeledContent("Noch offen", value: "\(pending)")
                    }
                }
                if let error = health.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.warning)
                }
            } else {
                Text("Apple Health ist auf diesem Gerät nicht verfügbar.")
                    .foregroundStyle(GravityColor.textSecondary)
            }
        } header: {
            Text("Apple Health")
        } footer: {
            Text(
                """
                Gravity schreibt Trainings, Körpergewicht, Körperfett und Taillenumfang nach Health und liest \
                Körpergewicht anderer Apps (z. B. einer Waage) sowie Herzfrequenz und Energie während deiner Trainings. \
                Was Gravity darf, legst du in der Health-App fest.
                """
            )
        }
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

import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Geräte-Einstellungen direkt im Training ändern (EX-12), z. B. wenn man die Sitzhöhe neu einstellt.
/// Gilt für das gewählte Gerät bzw. ohne Gerät für die Übung und erscheint ab dann bei jedem Training.
struct MachineSettingsSheet: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise

    @Environment(\.dismiss) private var dismiss
    @State private var settings: MachineSettings

    init(editor: WorkoutEditor, entry: WorkoutExercise) {
        self.editor = editor
        self.entry = entry
        _settings = State(initialValue: editor.machineSettings(for: entry))
    }

    var body: some View {
        NavigationStack {
            GravityForm {
                MachineSettingsSection(settings: $settings)
            }
            .navigationTitle(entry.variant?.name ?? entry.exercise?.name ?? String(localized: "Gerät"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern") {
                    editor.setMachineSettings(settings, for: entry)
                    dismiss()
                }
            }
        }
        .gravityFormSheet()
    }
}

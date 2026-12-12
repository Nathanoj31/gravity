import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Einstellungen › GtG (Grease the Groove): Übung, Sätze pro Tag und Wdh. je Satz.
///
/// Gezählt wird per „+1“ auf Home, im Homescreen-Widget, in der Live Activity und auf der Watch.
/// Wann erinnert wird, steht bei den Erinnerungen.
struct GtGSection: View {
    @AppStorage(GtGSettings.storageKey) private var data = Data()
    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]

    private static let footer = String(localized: """
        Jeder Tipp auf „+1“ trägt einen fertigen Satz ein. Er zählt für Bestleistungen und Volumen, \
        alle Sätze eines Tages landen in einem GtG-Training. Die Live Activity zeigt den Stand nach jedem \
        „+1“ für 15 Minuten auf dem Sperrbildschirm.
        """)

    var body: some View {
        GravityPanel(footer: Self.footer) {
            PanelToggleRow(
                title: "GtG auf Home zeigen",
                systemImage: "plus.circle.fill",
                tint: GravityColor.Data.strength,
                isOn: binding(\.isEnabled)
            )
            PanelLinkRow(
                title: "Übung",
                value: exerciseValue,
                valueColor: isExerciseMissing ? GravityColor.Status.warning : nil,
                systemImage: "figure.strengthtraining.functional",
                tint: GravityColor.Data.strength
            ) {
                GtGExercisePicker(exercises: exercises, selection: settings.exerciseID) { exercise in
                    update {
                        $0.exerciseID = exercise.id
                        $0.exerciseName = exercise.name
                    }
                }
            }
            PanelStepperRow(
                title: "Sätze pro Tag",
                systemImage: "number",
                tint: GravityColor.Data.strength,
                value: binding(\.setsPerDay),
                range: GtGSettings.setsRange,
                step: 1
            ) { "\($0)" }
            PanelStepperRow(
                title: "Wdh. je Satz",
                systemImage: "repeat",
                tint: GravityColor.Data.strength,
                value: binding(\.repsPerSet),
                range: GtGSettings.repsRange,
                step: 1
            ) { "\($0)" }
            PanelToggleRow(
                title: "Live Activity nach „+1“",
                systemImage: "platter.filled.bottom.iphone",
                tint: GravityColor.Data.strength,
                isOn: binding(\.showsLiveActivity)
            )
        }
    }

    private var settings: GtGSettings {
        data.isEmpty ? GtGSettings.load() : GtGSettings(data: data)
    }

    /// Gewählte Übung gibt es nicht mehr und keine gleichnamige: Zählen geht dann nicht.
    private var isExerciseMissing: Bool {
        let settings = settings
        if let id = settings.exerciseID, exercises.contains(where: { $0.id == id }) { return false }
        return !exercises.contains { $0.name.localizedCaseInsensitiveCompare(settings.exerciseName) == .orderedSame }
    }

    private var exerciseValue: String {
        isExerciseMissing ? String(localized: "Wählen") : settings.exerciseName
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<GtGSettings, Value>) -> Binding<Value> {
        Binding {
            settings[keyPath: keyPath]
        } set: { value in
            update { $0[keyPath: keyPath] = value }
        }
    }

    private func update(_ change: (inout GtGSettings) -> Void) {
        var copy = settings
        change(&copy)
        data = copy.data
    }
}

/// Übungsauswahl für GtG: Körpergewichtsübungen zuerst, mit Suche.
private struct GtGExercisePicker: View {
    let exercises: [Exercise]
    let selection: UUID?
    let onPick: (Exercise) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        DetailScreen("Übung") {
            GravityPanel {
                ForEach(filtered) { exercise in
                    Button {
                        onPick(exercise)
                        dismiss()
                    } label: {
                        PanelItem(exercise.name, systemImage: nil, tint: GravityColor.Data.strength) {
                            if exercise.id == selection {
                                Image(systemName: "checkmark")
                                    .font(.gravity(.subheadline, weight: .bold))
                                    .foregroundStyle(GravityColor.Status.success)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .searchable(text: $search, prompt: Text("Übung suchen"))
    }

    private var filtered: [Exercise] {
        let matching = search.isEmpty ? exercises : exercises.filter { $0.name.localizedCaseInsensitiveContains(search) }
        // Körpergewicht zuerst: GtG ist meist Klimmzüge, Dips oder Liegestütze.
        return matching.filter { $0.kind.usesBodyweight } + matching.filter { !$0.kind.usesBodyweight }
    }
}

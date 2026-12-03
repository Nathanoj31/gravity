import DesignSystem
import SwiftUI
import WorkoutSession

/// Standard-Pausen, Stange und verfügbare Hantelscheiben (SE-03).
struct TrainingSettingsSection: View {
    let session: WorkoutSessionController
    @State private var settings = TrainingSettings.load()

    var body: some View {
        Section {
            restStepper("Schwere Grundübungen", value: $settings.heavyCompoundRestSeconds)
            restStepper("Grundübungen", value: $settings.compoundRestSeconds)
            restStepper("Isolationsübungen", value: $settings.isolationRestSeconds)
        } header: {
            Text("Standard-Pausen")
        } footer: {
            Text("Gilt, wenn an der Übung oder im Plan keine eigene Pause hinterlegt ist.")
        }

        Section {
            Stepper(value: $settings.barWeight, in: 5...30, step: 2.5) {
                LabeledContent("Langhantelstange", value: GravityFormat.weight(settings.barWeight))
            }
            NavigationLink("Hantelscheiben") {
                PlatesEditor(plates: $settings.plates)
            }
        } header: {
            Text("Plattenrechner")
        }
        .onChange(of: settings) { _, newValue in
            newValue.save()
            session.apply(newValue)
        }
    }

    private func restStepper(_ title: String, value: Binding<Int>) -> some View {
        Stepper(value: value, in: 15...600, step: 15) {
            LabeledContent(title, value: GravityFormat.clock(TimeInterval(value.wrappedValue)))
        }
    }
}

/// Anzahl der Scheibenpaare je Größe; 0 blendet eine Größe im Plattenrechner aus.
private struct PlatesEditor: View {
    @Binding var plates: [TrainingSettings.Plate]

    var body: some View {
        List {
            Section {
                ForEach($plates) { $plate in
                    Stepper(value: $plate.pairs, in: 0...10) {
                        LabeledContent(GravityFormat.weight(plate.weight), value: plate.pairs == 0 ? "–" : "\(plate.pairs) Paare")
                    }
                }
            } footer: {
                Text("Ein Paar heißt je eine Scheibe pro Seite.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle("Hantelscheiben")
    }
}

import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Ziele einer Übung im Plan: Wdh.-Bereich und Ziel-RIR für die doppelte Progression (PL-01, Abschnitt 4.2).
struct PlanTargetsSheet: View {
    let entry: PlanExercise
    let repository: any PlanRepository

    @Environment(\.dismiss) private var dismiss
    @State private var lower: Int
    @State private var upper: Int
    @State private var rir: Int
    @State private var errorMessage: String?

    init(entry: PlanExercise, repository: any PlanRepository) {
        self.entry = entry
        self.repository = repository
        let range = entry.effectiveRepRange
        _lower = State(initialValue: range?.lower ?? 8)
        _upper = State(initialValue: range?.upper ?? 12)
        _rir = State(initialValue: entry.effectiveTargetRIR ?? 2)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Von \(lower) Wdh.", value: $lower, in: 1...50)
                        .onChange(of: lower) { _, value in upper = max(upper, value) }
                    Stepper("Bis \(upper) Wdh.", value: $upper, in: 1...50)
                        .onChange(of: upper) { _, value in lower = min(lower, value) }
                } header: {
                    Text("Wiederholungsbereich")
                } footer: {
                    Text("Schaffst du in allen Sätzen das obere Ende, schlägt Gravity beim nächsten Mal mehr Gewicht vor.")
                }
                Section {
                    Stepper("Ziel-RIR: \(rir)", value: $rir, in: 0...4)
                } footer: {
                    Text("Wiederholungen, die du am Satzende noch im Tank hast.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle(entry.exercise?.name ?? String(localized: "Ziele"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                }
            }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.medium, .large])
        .gravityTheme()
    }

    private func save() {
        entry.repRange = RepRange(lower: lower, upper: upper)
        entry.targetRIR = rir
        do {
            try repository.save()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

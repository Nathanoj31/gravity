import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Geräte-Variante anlegen oder bearbeiten (EX-05, EX-07).
struct VariantEditorView: View {
    let exercise: Exercise
    let variant: ExerciseVariant?
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var draft: VariantDraft
    @State private var errorMessage: String?

    init(exercise: Exercise, variant: ExerciseVariant?, repository: any ExerciseRepository) {
        self.exercise = exercise
        self.variant = variant
        self.repository = repository
        let equipment = exercise.equipment
        _draft = State(initialValue: variant?.draft ?? VariantDraft(
            equipment: equipment,
            weightStep: equipment.defaultWeightStep,
            barWeight: equipment == .barbell ? 20 : nil,
            isPlateLoaded: equipment == .barbell || equipment == .plateLoaded
        ))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, z. B. „Butterfly Marke A“", text: $draft.name)
                    Picker("Equipment", selection: $draft.equipment) {
                        ForEach(Equipment.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                }
                Section("Gewichte") {
                    LabeledContent("Gewichtsschritt") {
                        ValueStepper(.weight(step: 0.5), value: draft.weightStep) { draft.weightStep = max($0 ?? 2.5, 0.25) }
                            .frame(width: 160)
                    }
                    Toggle("Plate-loaded (mit Scheiben)", isOn: $draft.isPlateLoaded)
                    LabeledContent("Stangengewicht") {
                        ValueStepper(.weight(step: 2.5), value: draft.barWeight) { draft.barWeight = $0 }
                            .frame(width: 160)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle(variant == nil ? "Neues Gerät" : "Gerät bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                        .disabled(!draft.isValid)
                }
            }
            .errorAlert($errorMessage)
        }
        .gravityTheme()
    }

    private func save() {
        do {
            try repository.save(draft, to: variant, of: exercise)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Trainingsnotiz anlegen oder bearbeiten, für alle Geräte oder ein bestimmtes (EX-08).
struct NoteEditorView: View {
    let exercise: Exercise
    let note: ExerciseNote?
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var variantID: UUID?
    @State private var errorMessage: String?

    init(exercise: Exercise, note: ExerciseNote?, repository: any ExerciseRepository, variant: ExerciseVariant? = nil) {
        self.exercise = exercise
        self.note = note
        self.repository = repository
        _text = State(initialValue: note?.text ?? "")
        _variantID = State(initialValue: note?.variant?.id ?? variant?.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("z. B. Sitz Stufe 4, Griff eng", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }
                if !exercise.activeVariants.isEmpty {
                    Picker("Gilt für", selection: $variantID) {
                        Text("Alle Geräte").tag(UUID?.none)
                        ForEach(exercise.activeVariants) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle(note == nil ? "Neue Notiz" : "Notiz bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
        .gravityTheme()
    }

    private func save() {
        let variant = exercise.activeVariants.first { $0.id == variantID }
        do {
            try repository.saveNote(text, to: note, of: exercise, variant: variant)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

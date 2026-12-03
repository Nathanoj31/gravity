import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Übung anlegen oder bearbeiten (EX-01, EX-03, EX-11).
public struct ExerciseEditorView: View {
    private let repository: any ExerciseRepository
    private let exercise: Exercise?
    private let onSaved: @MainActor (Exercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: ExerciseDraft
    @State private var errorMessage: String?

    /// - Parameter exercise: `nil` legt eine neue Übung an.
    public init(
        repository: any ExerciseRepository,
        exercise: Exercise?,
        initialName: String = "",
        onSaved: @escaping @MainActor (Exercise) -> Void
    ) {
        self.repository = repository
        self.exercise = exercise
        self.onSaved = onSaved
        _draft = State(initialValue: exercise?.draft ?? ExerciseDraft(name: initialName))
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                        .textInputAutocapitalization(.words)
                    Picker("Typ", selection: $draft.kind) {
                        ForEach(ExerciseKind.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    Picker("Equipment", selection: $draft.equipment) {
                        ForEach(Equipment.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    if draft.kind != .cardio {
                        Toggle("Einseitig (links/rechts getrennt)", isOn: $draft.isUnilateral)
                    }
                }
                musclesSection
                restSection
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle(exercise == nil ? "Neue Übung" : "Übung bearbeiten")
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

    private var musclesSection: some View {
        Section("Muskeln") {
            NavigationLink {
                MuscleSelectionView(title: "Primär", selection: $draft.primaryMuscles, disabled: [])
            } label: {
                LabeledContent("Primär", value: MuscleSelectionView.summary(draft.primaryMuscles))
            }
            NavigationLink {
                MuscleSelectionView(title: "Sekundär", selection: $draft.secondaryMuscles, disabled: draft.primaryMuscles)
            } label: {
                LabeledContent("Sekundär", value: MuscleSelectionView.summary(draft.secondaryMuscles))
            }
        }
    }

    private var restSection: some View {
        Section {
            Toggle("Eigene Pausenzeit", isOn: hasCustomRest)
            if let seconds = draft.restSeconds {
                Stepper(value: restBinding(default: seconds), in: 15...600, step: 15) {
                    LabeledContent("Pause", value: GravityFormat.clock(TimeInterval(seconds)))
                }
            }
        } footer: {
            Text("Ohne eigene Pausenzeit startet der Pausentimer mit 2:00 (Aufwärmsätze 1:00).")
        }
    }

    private var hasCustomRest: Binding<Bool> {
        Binding {
            draft.restSeconds != nil
        } set: { isOn in
            draft.restSeconds = isOn ? 120 : nil
        }
    }

    private func restBinding(default seconds: Int) -> Binding<Int> {
        Binding {
            draft.restSeconds ?? seconds
        } set: { newValue in
            draft.restSeconds = newValue
        }
    }

    private func save() {
        do {
            let saved = try repository.save(draft, to: exercise)
            onSaved(saved)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Mehrfachauswahl von Muskelgruppen (BO-05).
struct MuscleSelectionView: View {
    let title: String
    @Binding var selection: Set<MuscleGroup>
    /// Bereits anders zugeordnete Muskeln, z. B. primäre bei der Auswahl der sekundären.
    let disabled: Set<MuscleGroup>

    var body: some View {
        List(MuscleGroup.allCases, id: \.self) { muscle in
            Button {
                if selection.contains(muscle) {
                    selection.remove(muscle)
                } else {
                    selection.insert(muscle)
                }
            } label: {
                HStack {
                    Text(muscle.displayName)
                        .foregroundStyle(disabled.contains(muscle) ? GravityColor.textTertiary : GravityColor.textPrimary)
                    Spacer()
                    if selection.contains(muscle) {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.tint)
                    }
                }
            }
            .disabled(disabled.contains(muscle))
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle(title)
    }

    static func summary(_ muscles: Set<MuscleGroup>) -> String {
        guard !muscles.isEmpty else { return String(localized: "Keine") }
        let names = MuscleGroup.allCases.filter(muscles.contains).map(\.displayName)
        return names.count > 2 ? "\(names.prefix(2).joined(separator: ", ")) +\(names.count - 2)" : names.joined(separator: ", ")
    }
}

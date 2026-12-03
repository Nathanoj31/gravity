import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Übungsauswahl, die das App-Target aus dem ExercisesFeature hereinreicht (architecture.md, Abschnitt 2.1).
public typealias ExercisePickerProvider = PickerProvider<Exercise>

/// Pausentimer mit Countdown, ±15 s und Überspringen (WO-11, WO-12).
struct RestTimerBanner: View {
    let session: WorkoutSessionController
    let timer: RestTimer

    var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            HStack {
                Label("Pause", systemImage: "timer")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(timerInterval: Date.now...max(timer.endsAt, .now), countsDown: true)
                    .font(.title2.weight(.bold).monospacedDigit())
            }
            ProgressView(timerInterval: timer.startedAt...max(timer.endsAt, timer.startedAt), countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            HStack(spacing: GravitySpacing.small) {
                adjustButton(seconds: -RestTimer.adjustmentStep, title: "−15 s")
                adjustButton(seconds: RestTimer.adjustmentStep, title: "+15 s")
                Spacer()
                Button("Überspringen") { session.skipRest() }
                    .font(.subheadline.weight(.semibold))
            }
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }

    private func adjustButton(seconds: TimeInterval, title: String) -> some View {
        Button(title) { session.adjustRest(by: seconds) }
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .buttonStyle(.bordered)
    }
}

/// Liste der Übungen eines Trainings plus „Übung hinzufügen“. Gemeinsam für live und nachgetragen.
struct WorkoutExerciseList: View {
    let editor: WorkoutEditor
    let picker: ExercisePickerProvider
    let exerciseRepository: any ExerciseRepository

    @State private var isPicking = false
    @State private var noteEntry: WorkoutExercise?
    @State private var replacingEntry: WorkoutExercise?
    @State private var platesEntry: WorkoutExercise?

    var body: some View {
        let current = editor.mode == .live ? editor.currentExercise : nil
        VStack(spacing: GravitySpacing.small) {
            ForEach(editor.exercises) { entry in
                ExerciseCard(editor: editor, entry: entry, isCurrent: entry.id == current?.id) { action in
                    switch action {
                    case .editNote(let entry): noteEntry = entry
                    case .replace(let entry): replacingEntry = entry
                    case .plates(let entry): platesEntry = entry
                    }
                }
            }
            Button {
                isPicking = true
            } label: {
                Label("Übung hinzufügen", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
        .gravityHaptic(.setCompleted, trigger: editor.completedSetCount)
        .sheet(isPresented: $isPicking) {
            picker.make { editor.add($0) }
        }
        .sheet(item: $noteEntry) { entry in
            WorkoutNoteSheet(entry: entry, repository: exerciseRepository)
        }
        .sheet(item: $replacingEntry) { entry in
            let all = (try? exerciseRepository.exercises(includeArchived: false)) ?? []
            ReplacementSheet(entry: entry, candidates: entry.exercise?.replacementCandidates(among: all) ?? []) { exercise in
                editor.replace(entry, with: exercise)
            }
        }
        .sheet(item: $platesEntry) { entry in
            if let calculator = editor.plateCalculator(for: entry) {
                PlateSheet(editor: editor, entry: entry, calculator: calculator)
            }
        }
        .errorAlert(Binding { editor.errorMessage } set: { editor.errorMessage = $0 })
    }
}

/// Schnelle Notiz zur Übung bzw. zum gewählten Gerät während des Trainings (EX-08).
struct WorkoutNoteSheet: View {
    let entry: WorkoutExercise
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var forVariantOnly = true

    var body: some View {
        NavigationStack {
            Form {
                TextField("z. B. Sitz Stufe 4", text: $text, axis: .vertical)
                    .lineLimit(2...6)
                if let variant = entry.variant {
                    Toggle("Nur für \(variant.name)", isOn: $forVariantOnly)
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Notiz")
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
        }
        .presentationDetents([.medium])
        .gravityTheme()
    }

    private func save() {
        guard let exercise = entry.exercise else { return }
        _ = try? repository.saveNote(text, to: nil, of: exercise, variant: forVariantOnly ? entry.variant : nil)
        dismiss()
    }
}

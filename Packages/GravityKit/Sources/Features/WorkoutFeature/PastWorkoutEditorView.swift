import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Training nachtragen oder nachträglich bearbeiten (WO-21): Datum, Uhrzeit, Dauer, Übungen und Sätze.
public struct PastWorkoutEditorView: View {
    private let editor: WorkoutEditor
    private let picker: ExercisePickerProvider
    private let exerciseRepository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var durationMinutes: Int

    public init(editor: WorkoutEditor, picker: ExercisePickerProvider, exerciseRepository: any ExerciseRepository) {
        self.editor = editor
        self.picker = picker
        self.exerciseRepository = exerciseRepository
        _start = State(initialValue: editor.workout.startedAt)
        _durationMinutes = State(initialValue: max(Int((editor.workout.duration() / 60).rounded()), 1))
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: GravitySpacing.medium) {
                    timeCard
                    WorkoutExerciseList(editor: editor, picker: picker, exerciseRepository: exerciseRepository)
                }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xLarge)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(GravityColor.background)
            .navigationTitle(editor.workout.source == .manual ? "Nachgetragen" : "Training bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .gravityTheme()
    }

    private var timeCard: some View {
        VStack(spacing: GravitySpacing.small) {
            DatePicker("Beginn", selection: $start)
            Stepper(value: $durationMinutes, in: 1...600, step: 5) {
                LabeledContent("Dauer", value: GravityFormat.duration(TimeInterval(durationMinutes * 60)))
            }
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .onChange(of: start) { applyTimes() }
        .onChange(of: durationMinutes) { applyTimes() }
    }

    private func applyTimes() {
        editor.reschedule(start: start, end: start.addingTimeInterval(TimeInterval(durationMinutes * 60)))
    }
}

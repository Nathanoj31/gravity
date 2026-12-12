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
    @State private var isEditingTime = false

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
                    header
                    if isEditingTime {
                        timeCard
                    }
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
                ConfirmToolbarItem { dismiss() }
            }
        }
        .gravitySheet()
    }

    /// Kopf wie beim Training (Variante 23A, 09.12.2026): Titel groß, darunter Tag, Uhrzeit und Dauer zum Antippen.
    private var header: some View {
        let exercises = editor.workout.orderedExercises
        let groups = exercises.flatMap(\.setGroups)
        let done = groups.count(where: \.isCompleted)
        return VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(editor.workout.displayTitle)
                .font(.gravity(.largeTitle, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(2)
            Button {
                withAnimation(.snappy) { isEditingTime.toggle() }
            } label: {
                HStack(spacing: GravitySpacing.xxSmall) {
                    Text(timeSummary)
                        .monospacedDigit()
                    Image(systemName: isEditingTime ? "chevron.up" : "pencil")
                        .font(.gravity(.footnote, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textSecondary)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Beginn und Dauer ändern")
            if !exercises.isEmpty {
                let exerciseText = GravityFormat.count(exercises.count, "Übung", "Übungen")
                Text("\(exerciseText) · \(done) von \(GravityFormat.count(groups.count, "Satz", "Sätzen"))")
                    .font(.gravity(.subheadline))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, GravitySpacing.xSmall)
    }

    /// Z. B. „Gestern · 18:00 · 1 h“.
    private var timeSummary: String {
        let calendar = Calendar.current
        let day: String = if calendar.isDateInToday(start) {
            String(localized: "Heute")
        } else if calendar.isDateInYesterday(start) {
            String(localized: "Gestern")
        } else {
            GravityFormat.day(start)
        }
        let time = start.formatted(.dateTime.hour().minute().locale(GravityFormat.locale))
        return "\(day) · \(time) · \(GravityFormat.duration(TimeInterval(durationMinutes * 60)))"
    }

    private var timeCard: some View {
        GravityPanel {
            PanelItem("Beginn", systemImage: "calendar", tint: GravityColor.cardio) {
                DatePicker("Beginn", selection: $start)
                    .labelsHidden()
            }
            PanelStepperRow(
                title: String(localized: "Dauer"),
                systemImage: "clock.fill",
                tint: GravityColor.strength,
                value: $durationMinutes,
                range: 1...600,
                step: 5
            ) { GravityFormat.duration(TimeInterval($0 * 60)) }
        }
        .onChange(of: start) { applyTimes() }
        .onChange(of: durationMinutes) { applyTimes() }
    }

    private func applyTimes() {
        editor.reschedule(start: start, end: start.addingTimeInterval(TimeInterval(durationMinutes * 60)))
    }
}

import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Ein vergangenes Training mit allen Übungen und Sätzen; bearbeiten oder löschen (WO-21).
public struct WorkoutDetailView: View {
    private let workout: Workout
    private let repository: any WorkoutRepository
    private let onEdit: @MainActor (Workout) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingDelete = false

    public init(workout: Workout, repository: any WorkoutRepository, onEdit: @escaping @MainActor (Workout) -> Void) {
        self.workout = workout
        self.repository = repository
        self.onEdit = onEdit
    }

    public var body: some View {
        let totals = workout.totals
        List {
            Section {
                LabeledContent("Datum", value: "\(GravityFormat.day(workout.startedAt)), \(GravityFormat.time(workout.startedAt))")
                LabeledContent("Dauer", value: GravityFormat.duration(workout.duration()))
                LabeledContent("Arbeitssätze", value: "\(totals.workingSets)")
                LabeledContent("Volumen", value: GravityFormat.volume(totals.volume))
                if let locker = workout.lockerNumber {
                    LabeledContent("Spind", value: locker)
                }
            }
            ForEach(workout.orderedExercises) { entry in
                Section(sectionTitle(entry)) {
                    ForEach(entry.setGroups) { group in
                        ForEach(group.sets) { set in
                            SetSummaryRow(set: set, kind: entry.exercise?.kind ?? .weightReps)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle(workout.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Bearbeiten") { onEdit(workout) }
            }
            ToolbarItem(placement: .secondaryAction) {
                Button("Löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .confirmationDialog("Training löschen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                dismiss()
                Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    try? repository.delete(workout)
                }
            }
        }
    }

    private func sectionTitle(_ entry: WorkoutExercise) -> String {
        let name = entry.exercise?.name ?? String(localized: "Gelöschte Übung")
        guard let variant = entry.variant else { return name }
        return "\(name) · \(variant.name)"
    }
}

/// Ein Satz in der Detailansicht.
struct SetSummaryRow: View {
    let set: SetEntry
    let kind: ExerciseKind

    var body: some View {
        HStack {
            Text(label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GravityColor.textSecondary)
                .frame(width: 90, alignment: .leading)
            Text(SetValuesFormat.describe(set.values, kind: kind))
                .monospacedDigit()
            Spacer()
            if !set.isCompleted {
                Text("offen")
                    .font(.caption)
                    .foregroundStyle(GravityColor.textTertiary)
            }
        }
    }

    private var label: String {
        let side = set.side == .both ? "" : " \(set.side.displayName)"
        return set.type == .working ? String(localized: "Satz\(side)") : "\(set.type.displayName)\(side)"
    }
}

/// Neues vergangenes Training anlegen (WO-21). Danach öffnet sich der Editor für Übungen und Sätze.
public struct AddPastWorkoutView: View {
    private let repository: any WorkoutRepository
    private let onCreated: @MainActor (Workout) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var start = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
    @State private var durationMinutes = 60
    @State private var errorMessage: String?

    public init(repository: any WorkoutRepository, onCreated: @escaping @MainActor (Workout) -> Void) {
        self.repository = repository
        self.onCreated = onCreated
    }

    public var body: some View {
        NavigationStack {
            Form {
                DatePicker("Beginn", selection: $start, in: ...Date.now)
                Stepper(value: $durationMinutes, in: 5...600, step: 5) {
                    LabeledContent("Dauer", value: GravityFormat.duration(TimeInterval(durationMinutes * 60)))
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Training nachtragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Weiter", action: create)
                }
            }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.medium])
        .gravityTheme()
    }

    private func create() {
        do {
            let workout = try repository.createPastWorkout(start: start, end: start.addingTimeInterval(TimeInterval(durationMinutes * 60)))
            dismiss()
            onCreated(workout)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Aktionen aus der Detailansicht, die andere Bereiche betreffen.
public enum WorkoutDetailAction {
    case edit(Workout)
    /// Gleiche Übungen und Sätze noch einmal trainieren (PL-04).
    case repeatWorkout(Workout)
    /// Als Vorlage speichern (PL-04).
    case saveTemplate(Workout, name: String)
}

/// Ein vergangenes Training mit allen Übungen und Sätzen; bearbeiten, wiederholen, als Vorlage sichern
/// oder löschen (WO-21, PL-04).
public struct WorkoutDetailView: View {
    private let workout: Workout
    private let repository: any WorkoutRepository
    private let onAction: @MainActor (WorkoutDetailAction) -> Void
    private let loadHealthMetrics: @MainActor (Workout) async -> WorkoutHealthMetrics?

    @Environment(\.dismiss) private var dismiss
    @Query(GravityQueries.finishedWorkouts) private var allWorkouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @State private var healthMetrics: WorkoutHealthMetrics?
    @State private var isConfirmingDelete = false
    @State private var isNamingTemplate = false
    @State private var templateName = ""

    /// - Parameter loadHealthMetrics: Herzfrequenz und Energie aus Apple Health (DA-03); `nil` ohne Abgleich.
    public init(
        workout: Workout,
        repository: any WorkoutRepository,
        loadHealthMetrics: @escaping @MainActor (Workout) async -> WorkoutHealthMetrics? = { _ in nil },
        onAction: @escaping @MainActor (WorkoutDetailAction) -> Void
    ) {
        self.workout = workout
        self.repository = repository
        self.loadHealthMetrics = loadHealthMetrics
        self.onAction = onAction
    }

    public var body: some View {
        let totals = workout.totals
        let analytics = WorkoutAnalytics(workouts: allWorkouts)
        let score = analytics.sessionScore(for: workout.id, weeklyTarget: weeklyTarget)
        let records = analytics.digest(for: workout.id)?.personalRecords ?? 0
        List {
            Section {
                LabeledContent("Datum", value: "\(GravityFormat.day(workout.startedAt)), \(GravityFormat.time(workout.startedAt))")
                LabeledContent("Dauer", value: GravityFormat.duration(workout.duration()))
                LabeledContent("Arbeitssätze", value: "\(totals.workingSets)")
                LabeledContent("Volumen", value: GravityFormat.volume(totals.volume))
                if let score {
                    LabeledContent("Session-Score", value: "\(score) / 100")
                }
                if records > 0 {
                    LabeledContent("Bestleistungen", value: "\(records)")
                }
                if let locker = workout.lockerNumber {
                    LabeledContent("Spind", value: locker)
                }
            }
            if let healthMetrics {
                HealthMetricsSection(metrics: healthMetrics)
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
        .task(id: workout.id) { healthMetrics = await loadHealthMetrics(workout) }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Bearbeiten") { onAction(.edit(workout)) }
            }
            ToolbarItem(placement: .secondaryAction) {
                Button("Wiederholen", systemImage: "arrow.clockwise") { onAction(.repeatWorkout(workout)) }
            }
            ToolbarItem(placement: .secondaryAction) {
                Button("Als Vorlage sichern", systemImage: "square.and.arrow.down") {
                    templateName = workout.displayTitle
                    isNamingTemplate = true
                }
            }
            ToolbarItem(placement: .secondaryAction) {
                Button("Löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .alert("Als Vorlage sichern", isPresented: $isNamingTemplate) {
            TextField("Name", text: $templateName)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") { onAction(.saveTemplate(workout, name: templateName)) }
        } message: {
            Text("Übungen, Geräte, Satztypen und Supersätze werden übernommen.")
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

/// Werte aus Apple Health während des Trainings (DA-03).
private struct HealthMetricsSection: View {
    let metrics: WorkoutHealthMetrics

    var body: some View {
        Section {
            if let average = metrics.averageHeartRate {
                LabeledContent("Ø Herzfrequenz", value: "\(Int(average.rounded())) bpm")
            }
            if let maximum = metrics.maximumHeartRate {
                LabeledContent("Max. Herzfrequenz", value: "\(Int(maximum.rounded())) bpm")
            }
            if let energy = metrics.activeEnergy {
                LabeledContent("Aktive Energie", value: "\(Int(energy.rounded())) kcal")
            }
        } header: {
            Label("Apple Health", systemImage: "heart.fill")
        }
    }
}

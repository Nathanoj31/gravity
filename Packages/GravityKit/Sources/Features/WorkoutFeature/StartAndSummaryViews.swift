import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI
import WorkoutSession

/// Training starten (WO-01), frei oder aus Plan-Tag bzw. Vorlage (PL-01, PL-04), optional mit Spindnummer (WO-02).
public struct StartWorkoutView: View {
    private let session: WorkoutSessionController
    private let blueprint: WorkoutBlueprint?
    private let onStarted: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var lockerNumber = ""
    @State private var errorMessage: String?
    @FocusState private var isLockerFocused: Bool

    public init(
        session: WorkoutSessionController,
        blueprint: WorkoutBlueprint? = nil,
        onStarted: @escaping @MainActor () -> Void
    ) {
        self.session = session
        self.blueprint = blueprint
        self.onStarted = onStarted
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Spindnummer (optional)", text: $lockerNumber)
                        .keyboardType(.numberPad)
                        .focused($isLockerFocused)
                } footer: {
                    Text("Die Spindnummer bleibt während des Trainings sichtbar.")
                }
                if let blueprint, !blueprint.entries.isEmpty {
                    Section(blueprint.title) {
                        Text(blueprint.entries.map(\.exercise.name).joined(separator: ", "))
                            .font(.footnote)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                }
                Section {
                    Button(action: start) {
                        Label(blueprint == nil ? "Freies Training starten" : "Training starten", systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Training starten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .onAppear { isLockerFocused = true }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.medium])
        .gravityTheme()
    }

    private func start() {
        do {
            try session.start(lockerNumber: lockerNumber, blueprint: blueprint)
            dismiss()
            onStarted()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Zusammenfassung nach dem Training (WO-20). Bestleistungen und Session-Score folgen mit M2/M5,
/// das Speichern in Apple Health mit M4.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    let onDone: @MainActor () -> Void
    @State private var didAppear = false
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget

    var body: some View {
        let analytics = WorkoutAnalytics(workouts: workouts)
        let digest = analytics.digest(for: summary.workoutID)
        let score = analytics.sessionScore(for: summary.workoutID, weeklyTarget: weeklyTarget)
        ScrollView {
            VStack(alignment: .leading, spacing: GravitySpacing.large) {
                Label("Training gesichert", systemImage: "checkmark.seal.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.tint)
                Text(summary.title)
                    .font(.headline)
                    .foregroundStyle(GravityColor.textSecondary)
                TileGrid {
                    if let score {
                        tile("Session-Score", "\(score)", accent: GravityColor.accentDefault)
                    }
                    if let records = digest?.personalRecords, records > 0 {
                        tile("Bestleistungen", "\(records)", accent: GravityColor.warning)
                    }
                    tile("Dauer", GravityFormat.duration(summary.duration), accent: GravityColor.accentDefault)
                    tile("Übungen", "\(summary.exerciseCount)", accent: GravityColor.strength)
                    tile("Arbeitssätze", "\(summary.totals.workingSets)", accent: GravityColor.strength)
                    tile("Volumen", GravityFormat.volume(summary.totals.volume), accent: GravityColor.strength)
                    if summary.totals.cardioSeconds > 0 {
                        tile("Cardio", GravityFormat.duration(summary.totals.cardioSeconds), accent: GravityColor.cardio)
                    }
                    if summary.totals.cardioMeters > 0 {
                        tile("Distanz", GravityFormat.distance(summary.totals.cardioMeters), accent: GravityColor.cardio)
                    }
                }
            }
            .padding(GravitySpacing.screenHorizontal)
        }
        .navigationTitle("Zusammenfassung")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fertig", action: onDone)
            }
        }
        .gravityHaptic(.workoutFinished, trigger: didAppear)
        .onAppear { didAppear = true }
    }

    private func tile(_ title: String, _ value: String, accent: Color) -> some View {
        GravityTile(title: title, value: value, accent: accent, showsDisclosure: false)
    }
}

import Analytics
import DesignSystem
import Domain
import MusicService
import Persistence
import SwiftData
import SwiftUI
import WorkoutSession

/// Training starten (WO-01), frei oder aus Plan-Tag bzw. Vorlage (PL-01, PL-04).
///
/// Die Spindnummer (WO-02) kommt groß über ein eigenes Ziffernfeld, damit sie sich im Gym
/// ohne Zielen eintippen lässt. Abschaltbar in den Einstellungen. Darunter lässt sich die Musik
/// schon vor dem ersten Satz verbinden.
public struct StartWorkoutView: View {
    private let session: WorkoutSessionController
    private let blueprint: WorkoutBlueprint?
    private let music: (any MusicControlling)?
    private let onStarted: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(WorkoutPreferences.asksForLockerKey) private var asksForLocker = true
    @State private var lockerNumber = ""
    @State private var errorMessage: String?

    public init(
        session: WorkoutSessionController,
        blueprint: WorkoutBlueprint? = nil,
        music: (any MusicControlling)? = nil,
        onStarted: @escaping @MainActor () -> Void
    ) {
        self.session = session
        self.blueprint = blueprint
        self.music = music
        self.onStarted = onStarted
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.medium) {
                if let blueprint, !blueprint.entries.isEmpty {
                    planSummary(blueprint)
                }
                Spacer(minLength: 0)
                if asksForLocker {
                    LockerNumberEntry(number: $lockerNumber)
                } else {
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                if let music {
                    MusicBar(music: music)
                }
                startButton
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.medium)
            .background(GravityColor.background)
            .navigationTitle(blueprint?.title ?? String(localized: "Freies Training"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", systemImage: "xmark") { dismiss() }
                }
            }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.large])
        .gravityTheme()
    }

    private var startButton: some View {
        Button(action: start) {
            Label(startTitle, systemImage: "play.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, GravitySpacing.small)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
    }

    private var startTitle: String {
        if asksForLocker && lockerNumber.isEmpty {
            return String(localized: "Ohne Spind starten")
        }
        return blueprint == nil ? String(localized: "Freies Training starten") : String(localized: "Training starten")
    }

    private func planSummary(_ blueprint: WorkoutBlueprint) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text("\(blueprint.entries.count) Übungen")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
            Text(blueprint.entries.map(\.exercise.name).joined(separator: " · "))
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }

    private func start() {
        do {
            try session.start(lockerNumber: asksForLocker ? lockerNumber : nil, blueprint: blueprint)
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
                if let locker = summary.lockerNumber {
                    LockerReminder(number: locker)
                }
                Label("Training gesichert", systemImage: "checkmark.seal.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.tint)
                Text(summary.title)
                    .font(.headline)
                    .foregroundStyle(GravityColor.textSecondary)
                TileGrid {
                    if let score {
                        tile("Session-Score", "\(score)", accent: GravityColor.accent)
                    }
                    if let records = digest?.personalRecords, records > 0 {
                        tile("Bestleistungen", "\(records)", accent: GravityColor.warning)
                    }
                    tile("Dauer", GravityFormat.duration(summary.duration), accent: GravityColor.accent)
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

/// Erinnerung an den Spind nach dem Training (WO-02): groß, damit sie auf dem Weg zur Umkleide ins Auge fällt.
struct LockerReminder: View {
    let number: String

    var body: some View {
        HStack(spacing: GravitySpacing.medium) {
            Image(systemName: "lock.open.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(.white.opacity(0.18), in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("Dein Spind")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Text(number)
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.accent.gradient, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

import Analytics
import DesignSystem
import Domain
import InsightsEngine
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
                    PanelEmptyState(
                        blueprint?.title ?? String(localized: "Freies Training"),
                        message: String(localized: "Bereit, wenn du es bist."),
                        systemImage: "dumbbell.fill",
                        tint: GravityColor.accent,
                        isFramed: false
                    )
                }
                Spacer(minLength: 0)
                if let music {
                    MusicBar(music: music)
                }
                startButton
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.medium)
            .screenBackground(.plain)
            .navigationTitle(blueprint?.title ?? String(localized: "Freies Training"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
            }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.large])
        .gravitySheet()
    }

    private var startButton: some View {
        PrimaryActionButton(startTitle, systemImage: "play.fill", action: start)
    }

    private var startTitle: String {
        if asksForLocker && lockerNumber.isEmpty {
            return String(localized: "Ohne Spind starten")
        }
        return blueprint == nil ? String(localized: "Freies Training starten") : String(localized: "Training starten")
    }

    private func planSummary(_ blueprint: WorkoutBlueprint) -> some View {
        GravityPanel {
            PanelItem(
                GravityFormat.count(blueprint.entries.count, String(localized: "Übung"), String(localized: "Übungen")),
                subtitle: blueprint.entries.map(\.exercise.name).joined(separator: " · "),
                systemImage: "list.bullet",
                tint: GravityColor.strength
            )
        }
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

/// Zusammenfassung nach dem Training (WO-20) als Missionsbericht (Design-Runde 4, 12F, `MissionReport.swift`):
/// Kopf mit Zeitraum, Spind, Kennzahlen im Raster, Protokoll je Übung, Muskeln und neue Abzeichen.
///
/// Plausibilität: Kurz- und Testeinheiten (unter 5 Minuten) bekommen keinen Score und feiern keine
/// Bestleistungen, sondern zeigen einen neutralen Hinweis.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    /// Aktive kcal, live gemessen von der Apple Watch (9C); `nil` ohne Watch.
    var activeEnergy: Double?
    let onDone: @MainActor () -> Void
    @State private var didAppear = false
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @Query(GravityQueries.skillExercises) private var skillExercises: [Exercise]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(WeeklyGoalPlan.storageKey) private var goalStorage = ""
    @AppStorage(PlannedRestDays.storageKey) private var restDaysStorage = ""
    @AppStorage(GtGSettings.storageKey) private var gtgSettings: Data?

    private var goalContext: WeeklyGoalContext {
        WeeklyGoalContext(planStorage: goalStorage, restDaysStorage: restDaysStorage, gtgSettings: gtgSettings, legacyGymTarget: weeklyTarget)
    }

    var body: some View {
        // Nach „Fertigstellen“ rechnet die Zusammenfassung alle Bestleistungen neu: so lange das Skeleton.
        SkeletonGate(.detail) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let digest = analytics.digest(for: summary.workoutID)
        let score = analytics.sessionScore(for: summary.workoutID, weeklyTarget: weeklyTarget)
        let isShort = digest?.isShortSession ?? false
        let records = isShort ? 0 : digest?.personalRecords ?? 0
        let newMilestones = isShort ? [] : MilestoneReport
            .cached(
                workouts,
                exercises: skillExercises,
                goal: goalContext
            )
            .achieved(since: summary.startedAt)
        let workout = workouts.first { $0.id == summary.workoutID }
        let earlier = workouts.filter { $0.startedAt < summary.startedAt }
        let lines = workout.map { ReportExerciseLine.lines(for: $0, earlier: earlier) } ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: GravitySpacing.large) {
                ReportHeader(summary: summary)
                if let locker = summary.lockerNumber {
                    LockerReminder(number: locker)
                }
                if isShort {
                    ShortSessionNote()
                }
                ReportStatGrid(stats: stats(score: score, records: records, workout: workout, earlier: earlier))
                if !lines.isEmpty {
                    ReportExerciseLog(lines: lines)
                }
                if let digest, !isShort {
                    ReportMuscles(setsPerMuscle: digest.setsPerMuscle)
                }
                if !newMilestones.isEmpty {
                    SummaryMilestones(milestones: newMilestones)
                }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
        .screenBackground(.starField)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ConfirmToolbarItem(action: onDone)
        }
        .gravityHaptic(.workoutFinished, trigger: didAppear)
        .onAppear { didAppear = true }
    }

    /// Kennzahlen des Berichts; was es nicht gibt (z. B. Cardio), fehlt.
    private func stats(score: Int?, records: Int, workout: Workout?, earlier: [Workout]) -> [ReportStat] {
        let totals = summary.totals
        var stats = [ReportStat(label: "DAUER", value: GravityFormat.clock(summary.duration))]
        if let score {
            stats.append(ReportStat(label: "SCORE", value: "\(score)/100", color: GravityColor.Data.strength))
        }
        if totals.volume > 0 {
            stats.append(ReportStat(label: "VOLUMEN", value: GravityFormat.volume(totals.volume)))
        }
        if let change = volumeChange(workout: workout, earlier: earlier) {
            stats.append(ReportStat(label: "VS. LETZTES MAL", value: ReportExerciseLog.percent(change), color: ReportExerciseLog.color(change)))
        }
        if totals.workingSets > 0 {
            stats.append(ReportStat(label: "SÄTZE", value: "\(totals.workingSets)"))
        }
        if let reps = workout.map(Self.totalReps), reps > 0 {
            stats.append(ReportStat(label: "WDH.", value: "\(reps)"))
        }
        if summary.exerciseCount > 0 {
            stats.append(ReportStat(label: "ÜBUNGEN", value: "\(summary.exerciseCount)"))
        }
        stats.append(ReportStat(
            label: "REKORDE",
            value: String(format: "%02d", records),
            color: records > 0 ? GravityColor.Data.records : GravityColor.textPrimary
        ))
        if let rest = summary.rest {
            stats.append(ReportStat(label: "Ø PAUSE", value: GravityFormat.clock(rest.averageSeconds)))
        }
        if totals.workingSets > 0, summary.duration > 0 {
            let perSet = summary.duration / Double(totals.workingSets)
            stats.append(ReportStat(label: "ZEIT JE SATZ", value: GravityFormat.clock(perSet)))
        }
        return stats + energyAndCardioStats(totals)
    }

    /// kcal von der Watch (9C), Cardio-Dauer und Distanz.
    private func energyAndCardioStats(_ totals: WorkoutTotals) -> [ReportStat] {
        var stats: [ReportStat] = []
        if let activeEnergy, activeEnergy >= 1 {
            stats.append(ReportStat(label: "KCAL", value: "\(Int(activeEnergy.rounded()))", color: GravityColor.Data.strength))
        }
        if totals.cardioSeconds > 0 {
            stats.append(ReportStat(label: "CARDIO", value: GravityFormat.duration(totals.cardioSeconds)))
        }
        if totals.cardioMeters > 0 {
            stats.append(ReportStat(label: "DISTANZ", value: GravityFormat.distance(totals.cardioMeters)))
        }
        return stats
    }

    /// Volumen gegenüber dem letzten Training desselben Plan-Tags (ohne Plan: gleicher Name).
    private func volumeChange(workout: Workout?, earlier: [Workout]) -> Double? {
        guard let workout, summary.totals.volume > 0 else { return nil }
        let planDayID = workout.planDay?.id
        let previous = earlier.first { candidate in
            if let planDayID { return candidate.planDay?.id == planDayID }
            return candidate.title != nil && candidate.title == workout.title
        }
        guard let previousVolume = previous?.totals.volume, previousVolume > 0 else { return nil }
        return summary.totals.volume / previousVolume - 1
    }

    private static func totalReps(_ workout: Workout) -> Int {
        workout.loggedSets.filter(\.countsTowardStatistics).reduce(0) { $0 + ($1.values.reps ?? 0) }
    }
}

/// Neue Abzeichen aus diesem Training (AN-16): ruhig als Liste, ohne Feier-Animation.
private struct SummaryMilestones: View {
    let milestones: [Milestone]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text(milestones.count == 1 ? "Neues Abzeichen" : "Neue Abzeichen")
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textPrimary)
            ForEach(milestones) { milestone in
                HStack(spacing: GravitySpacing.small) {
                    BadgeMedal(
                        systemImage: milestone.definition.systemImage,
                        color: milestone.definition.category.color,
                        isAchieved: true,
                        size: 40
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(milestone.definition.title)
                            .font(.gravity(.subheadline, weight: .semibold))
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(milestone.definition.detail)
                            .font(.gravity(.caption))
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
    }
}

/// Neutraler Hinweis statt Score bei Kurz- und Testeinheiten.
private struct ShortSessionNote: View {
    var body: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            Image(systemName: "stopwatch")
                .font(.gravity(.title3))
                .foregroundStyle(GravityColor.textSecondary)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Kurze Einheit")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(
                    "Unter 5 Minuten gibt es keinen Session-Score und keine Bestleistungen-Feier. "
                        + "War es nur ein Test, kannst du das Training im Verlauf löschen."
                )
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .accessibilityElement(children: .combine)
    }
}

/// Erinnerung an den Spind nach dem Training (WO-02): groß, damit sie auf dem Weg zur Umkleide ins Auge fällt,
/// aber neutral statt rot gefüllt.
struct LockerReminder: View {
    let number: String

    var body: some View {
        HStack(spacing: GravitySpacing.medium) {
            Image(systemName: "lock.open.fill")
                .font(.gravity(size: 26, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 56, height: 56)
                .outlineBackground(.rect(cornerRadius: GravityRadius.quickAccess, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("Dein Spind")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                Text(number)
                    .font(.gravity(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .accessibilityElement(children: .combine)
    }
}

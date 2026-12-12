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
            .background(GravityColor.background)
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

/// Zusammenfassung nach dem Training (WO-20), offen wie bei Bevel: mittig ein Kopf mit Name und Dauer,
/// darunter der Spind, der Session-Score als eigene Karte und die Kennzahlen ohne Trennlinien.
///
/// Plausibilität: Kurz- und Testeinheiten (unter 5 Minuten) bekommen keinen Score und feiern keine
/// Bestleistungen, sondern zeigen einen neutralen Hinweis.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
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
        let items = statItems(records: records)
        let newMilestones = isShort ? [] : MilestoneReport
            .cached(
                workouts,
                exercises: skillExercises,
                goal: goalContext
            )
            .achieved(since: summary.startedAt)
        ScrollView {
            VStack(spacing: GravitySpacing.large) {
                SummaryHero(summary: summary)
                VStack(spacing: GravitySpacing.medium) {
                    if let locker = summary.lockerNumber {
                        LockerReminder(number: locker)
                    }
                    if isShort {
                        ShortSessionNote()
                    } else if let score {
                        SummaryScoreCard(score: score, records: records)
                    }
                    if !items.isEmpty {
                        StatGrid(items)
                    }
                    if !newMilestones.isEmpty {
                        SummaryMilestones(milestones: newMilestones)
                    }
                }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
        .background { SummaryBackground() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ConfirmToolbarItem(action: onDone)
        }
        .gravityHaptic(.workoutFinished, trigger: didAppear)
        .onAppear { didAppear = true }
    }

    private func statItems(records: Int) -> [StatItem] {
        let totals = summary.totals
        var items: [StatItem] = []
        if summary.exerciseCount > 0 {
            items.append(StatItem(String(localized: "Übungen"), value: "\(summary.exerciseCount)"))
        }
        if totals.workingSets > 0 {
            items.append(StatItem(String(localized: "Arbeitssätze"), value: "\(totals.workingSets)"))
        }
        if totals.volume > 0 {
            items.append(StatItem(String(localized: "Volumen"), value: GravityFormat.volume(totals.volume)))
        }
        if records > 0 {
            items.append(StatItem(String(localized: "Bestleistungen"), value: "\(records)"))
        }
        if let rest = summary.rest {
            items.append(StatItem(String(localized: "Ø Pause"), value: GravityFormat.clock(rest.averageSeconds)))
        }
        if totals.cardioSeconds > 0 {
            items.append(StatItem(String(localized: "Cardio"), value: GravityFormat.duration(totals.cardioSeconds)))
        }
        if totals.cardioMeters > 0 {
            items.append(StatItem(String(localized: "Distanz"), value: GravityFormat.distance(totals.cardioMeters)))
        }
        return items
    }
}

/// Mittiger Kopf: Symbol, Name, Datum und groß die Dauer. Darunter dezent „Im Verlauf gesichert“.
private struct SummaryHero: View {
    let summary: WorkoutSummary

    var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            Image(systemName: "hands.clap.fill")
                .font(.gravity(size: 52))
                .foregroundStyle(GravityColor.Data.strength)
                .padding(.bottom, GravitySpacing.xxSmall)
                .accessibilityHidden(true)
            Text(summary.title)
                .font(.gravity(.title, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .multilineTextAlignment(.center)
            Text("\(GravityFormat.day(summary.startedAt)) · \(GravityFormat.time(summary.startedAt))")
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
            Text(GravityFormat.duration(summary.duration))
                .font(.gravity(size: 52, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, GravitySpacing.xSmall)
            Label("Im Verlauf gesichert", systemImage: "checkmark.circle.fill")
                .font(.gravity(.footnote, weight: .semibold))
                .foregroundStyle(GravityColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, GravitySpacing.medium)
        .accessibilityElement(children: .combine)
    }
}

/// Session-Score als Karte wie Bevels „Aktivitätsbelastung“: Ring links, Einordnung rechts.
private struct SummaryScoreCard: View {
    let score: Int
    let records: Int

    var body: some View {
        HStack(spacing: GravitySpacing.medium) {
            ZStack {
                Circle().stroke(GravityColor.Data.strength.opacity(0.18), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: CGFloat(min(max(score, 0), 100)) / 100)
                    .stroke(GravityColor.Data.strength, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(score)")
                    .font(.gravity(.title2, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text("Session-Score")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(rating)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                if records > 0 {
                    Label(
                        records == 1 ? String(localized: "1 neue Bestleistung") : String(localized: "\(records) neue Bestleistungen"),
                        systemImage: "trophy.fill"
                    )
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.Data.records)
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .accessibilityElement(children: .combine)
    }

    private var rating: String {
        switch score {
        case 80...: String(localized: "Starke Einheit, von 100 Punkten")
        case 60..<80: String(localized: "Solide Einheit, von 100 Punkten")
        default: String(localized: "Lockere Einheit, von 100 Punkten")
        }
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

/// Weicher Verlauf von oben wie bei Bevels Abschluss-Screen, in der Kraft-Farbe statt Konfetti.
private struct SummaryBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            GravityColor.background
            RadialGradient(
                colors: [GravityColor.Data.strength.opacity(0.18), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 380
            )
            .frame(height: 420)
        }
        .ignoresSafeArea()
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
                .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous))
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

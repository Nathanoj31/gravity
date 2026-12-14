import Analytics
import DesignSystem
import Domain
import GymOccupancyService
import InsightsEngine
import NotificationService
import Persistence
import ProgressionEngine
import SwiftData
import SwiftUI

/// Home-Tab: Wochenkopf, Heute-Karte, Schnellzugriff und Auslastung oben, Deload-Hinweis und darunter das Kachel-Dashboard
/// (requirements.md, Abschnitt 2.2; AN-01, AN-13).
public struct HomeView: View {
    private let onAction: @MainActor (HomeAction) -> Void
    private let loadFitness: @MainActor ([Workout]) async -> FitnessHealthData?
    private let notifications: (any NotificationScheduling)?
    private let reminders: ReminderCenter?
    private let canStartReminder: @MainActor (ReminderKind) -> Bool
    private let hasActiveWorkout: Bool

    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @Query(GravityQueries.bodyMeasurements) private var measurements: [BodyMeasurement]
    @Query(GravityQueries.activePlans) private var plans: [Plan]
    @Query(GravityQueries.skillExercises) private var skillExercises: [Exercise]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(PlannedRestDays.storageKey) private var restDaysStorage = ""
    @AppStorage(WeeklyGoalPlan.storageKey) private var goalStorage = ""
    @AppStorage(GtGSettings.storageKey) private var gtgSettings: Data?
    @AppStorage("dashboard.deloadDismissedUntil") private var deloadDismissedUntil: Double = 0
    @AppStorage(ScheduledPlanDay.handledMissedKey) private var handledMissedDay = ""
    @AppStorage(GymSettings.isOccupancyEnabledKey) private var showsOccupancy = true
    @AppStorage(WeekStorySettings.isReminderEnabledKey) private var isWeekStoryReminderOn = true
    @AppStorage(WeekStorySettings.lastSeenWeekKey) private var lastSeenWeekStory: Double = 0
    /// Zuletzt angesehenes oder ausgeblendetes Monats-Wrapped (`ReviewMonth.id`).
    @AppStorage("monthWrapped.lastSeen") private var lastSeenMonthWrapped = 0
    @AppStorage(NutritionGoals.proteinGoalKey) private var proteinGoal = NutritionGoals.defaultProteinGoal
    @AppStorage(NutritionGoals.energyGoalKey) private var energyGoal = NutritionGoals.defaultEnergyGoal
    @AppStorage(GtGSettings.storageKey) private var gtgSettingsData = Data()
    @State private var layout = DashboardLayout.load()
    @State private var isEditing = false
    @State private var occupancy: GymOccupancyModel
    @State private var fitness: FitnessHealthData?

    /// - Parameter loadFitness: Werte aus Apple Health für „Herz & Fitness“ zu den übergebenen Trainings
    ///   (Energie, Puls) sowie VO₂max und Ruhepuls; `nil` ohne Health-Abgleich.
    /// - Parameter notifications: plant die Sonntags-Mitteilung zum Wochen-Rückblick; `nil` in Previews.
    /// - Parameter reminders: Erinnerungen für die Tagesleiste „Dein Tag“; `nil` blendet sie aus.
    /// - Parameter canStartReminder: Ob die App die Sache einer Erinnerung starten kann (Knopf „Start“).
    /// - Parameter hasActiveWorkout: Die Karte „Heute“ bietet dann „Fortsetzen“ statt eines neuen Starts.
    public init(
        occupancy: any GymOccupancyProviding,
        notifications: (any NotificationScheduling)? = nil,
        reminders: ReminderCenter? = nil,
        canStartReminder: @escaping @MainActor (ReminderKind) -> Bool = { _ in false },
        hasActiveWorkout: Bool = false,
        loadFitness: @escaping @MainActor ([Workout]) async -> FitnessHealthData? = { _ in nil },
        onAction: @escaping @MainActor (HomeAction) -> Void
    ) {
        _occupancy = State(initialValue: GymOccupancyModel(provider: occupancy))
        self.notifications = notifications
        self.reminders = reminders
        self.canStartReminder = canStartReminder
        self.hasActiveWorkout = hasActiveWorkout
        self.loadFitness = loadFitness
        self.onAction = onAction
    }

    public var body: some View {
        // Erst das Skeleton, dann das Dashboard: Die Kacheln rechnen beim ersten Zeichnen viel.
        SkeletonGate(.dashboard, title: "Home") {
            dashboard
        }
        .navigationDestination(for: HomeRoute.self) { destination(for: $0) }
        .sheet(isPresented: $isEditing) {
            DashboardEditor(layout: $layout)
        }
        .onChange(of: layout) { _, newValue in newValue.save() }
        .task(id: showsOccupancy) {
            if showsOccupancy { await occupancy.load() }
        }
        .task(id: workouts.count) {
            // Energie und Puls nur für diese und letzte Woche: mehr zeigen die Kacheln nicht.
            // Protein, Kalorien und Schlaf kommen für 90 Tage mit (Detailseiten bis 3 Monate).
            let start = Date.now.addingTimeInterval(-15 * 86_400)
            fitness = await loadFitness(workouts.filter { $0.startedAt >= start })
        }
        // Sonntags-Mitteilung mit den Zahlen der laufenden Woche, nach jedem Training neu geplant.
        .task(id: "\(workouts.count)-\(isWeekStoryReminderOn)-\(weeklyTarget)") {
            guard let notifications else { return }
            WeekStoryReminder.update(
                notifications,
                analytics: WorkoutAnalytics.cached(workouts),
                weeklyTarget: weeklyTarget,
                isEnabled: isWeekStoryReminderOn
            )
        }
    }

    @ViewBuilder private var dashboard: some View {
        let goal = goalContext
        let data = DashboardData(
            analytics: WorkoutAnalytics.cached(workouts),
            bodyWeights: measurements.filter { $0.kind == .bodyWeight }.map { DatedValue(date: $0.date, value: $0.value) },
            goalContext: goal,
            fitness: fitness,
            milestones: MilestoneReport.cached(workouts, exercises: skillExercises, goal: goal),
            proteinGoal: Double(proteinGoal),
            energyGoal: Double(energyGoal),
            now: .now
        )
        // Kopf mit Begrüßung und „Heute dran“ statt großem Titel (Design-Runde 4, 5B), darunter das Wochenziel.
        GravityScreen("Home", showsLargeTitle: false) {
            HomeGreeting(now: data.now)
            if let upNext = UpNextPlanDay.find(in: plans, now: data.now) {
                UpNextCard(upNext: upNext, hasActiveWorkout: hasActiveWorkout, now: data.now, onAction: onAction)
                missedDayPrompt(upNext, now: data.now)
            }
            NavigationLink(value: HomeRoute.weeklyGoal) {
                HomeWeekHeader(data: data)
            }
            .buttonStyle(.plain)
            gtgCard(now: data.now)
            if let reminders {
                DayLineCard(
                    reminders: reminders,
                    canStart: canStartReminder,
                    onStart: { onAction(.startReminder($0)) },
                    onUndoGtG: { onAction(.undoGtGSet) }
                )
            }
            quickAccess
            if showsOccupancy {
                NavigationLink(value: HomeRoute.gymOccupancy) {
                    GymOccupancyCard(model: occupancy)
                }
                .buttonStyle(.plain)
            }
        } content: {
            weekStoryTeaser(data)
            monthWrappedTeaser(data)
            deloadHint(data)
            HomeGoalsSection(workoutCount: workouts.count, onAction: onAction)
            if workouts.isEmpty {
                Label("Die Kacheln füllen sich, sobald du Trainings loggst.", systemImage: "info.circle")
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            ForEach(layout.orderedSections.filter { !layout.hiddenSections.contains($0) }) { section in
                let tiles = layout.tiles(in: section, from: DashboardTiles.all)
                if !tiles.isEmpty {
                    VStack(alignment: .leading, spacing: GravitySpacing.small) {
                        // Kein „Bearbeiten“ je Abschnitt: Anpassen geht zentral über den Knopf unten.
                        SectionHeader(section.title)
                        // Breite Kacheln stehen über dem Raster, der Rest zu zweit nebeneinander.
                        ForEach(tiles.filter(\.isWide), id: \.id) { tile in
                            tileView(tile, data: data)
                        }
                        let regular = tiles.filter { !$0.isWide }
                        if !regular.isEmpty {
                            TileGrid {
                                ForEach(regular, id: \.id) { tile in
                                    tileView(tile, data: data)
                                }
                            }
                        }
                    }
                }
            }
            Button("Dashboard anpassen", systemImage: "slider.horizontal.3") { isEditing = true }
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.Action.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    /// Wochenziel, Ruhetage und GtG-Tagesziel aus den Einstellungen.
    private var goalContext: WeeklyGoalContext {
        WeeklyGoalContext(planStorage: goalStorage, restDaysStorage: restDaysStorage, gtgSettings: gtgSettings, legacyGymTarget: weeklyTarget)
    }

    // MARK: - Abschnitte

    /// „GtG heute“, solange GtG in den Einstellungen an ist.
    @ViewBuilder private func gtgCard(now: Date) -> some View {
        let settings = gtgSettingsData.isEmpty ? GtGSettings.load() : GtGSettings(data: gtgSettingsData)
        if settings.isEnabled {
            // Trainings sind neueste zuerst: Nur die von heute durchsehen.
            let calendar = Calendar.current
            let today = workouts.prefix { calendar.isDate($0.startedAt, inSameDayAs: now) || $0.startedAt > now }
            let sets = today.filter { $0.trainingKind == .gtg }.flatMap(\.gtgSets)
            GtGCard(settings: settings, progress: GtGProgress.on(now, sets: sets, settings: settings, calendar: calendar), onAction: onAction)
        }
    }

    /// Runde Schnellzugriffe, alle ohne Wischen sichtbar.
    private var quickAccess: some View {
        ActionCircleRow {
            ActionCircle(
                "Frei",
                accessibilityTitle: String(localized: "Freies Training"),
                systemImage: "bolt.fill",
                color: GravityColor.Data.strength
            ) {
                onAction(.startFreeWorkout)
            }
            ActionCircle("Pläne", systemImage: "list.bullet.rectangle.fill", color: GravityColor.Data.strength) { onAction(.openPlans) }
            ActionCircle("Gewicht", systemImage: "scalemass.fill", color: GravityColor.Data.body) { onAction(.logBodyWeight) }
            ActionCircle("Cardio", systemImage: "figure.run", color: GravityColor.Data.cardio) { onAction(.startCardio) }
        }
    }

    @ViewBuilder
    private func tileView(_ tile: any DashboardTile, data: DashboardData) -> some View {
        switch tile.destination(data) {
        case .route(let route):
            NavigationLink(value: route) { tile.makeView(data) }
                .buttonStyle(.plain)
        case .action(let action):
            Button { onAction(action) } label: { tile.makeView(data) }
                .buttonStyle(.plain)
        case nil:
            tile.makeView(data)
        }
    }

    /// Karte „Push am Montag verpasst“ bei festen Wochentagen (Variante 3C), bis sie beantwortet oder trainiert wurde.
    @ViewBuilder
    private func missedDayPrompt(_ upNext: UpNextPlanDay, now: Date) -> some View {
        if let missed = upNext.missed, missed.key != handledMissedDay, !hasActiveWorkout {
            let isPlannedToday = upNext.date.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false
            MissedDayPrompt(
                missedName: missed.day.name,
                missedWeekday: GravityFormat.weekdayName(Calendar.current.component(.weekday, from: missed.date)),
                plannedName: isPlannedToday ? upNext.day.name : nil,
                canStart: !missed.day.orderedExercises.isEmpty
            ) {
                handledMissedDay = missed.key
                onAction(.startPlanDay(missed.day.id))
            } onKeep: {
                handledMissedDay = missed.key
            }
        }
    }

    /// Wochen-Rückblick als Story, sonntags und montags (AN-06).
    @ViewBuilder
    private func weekStoryTeaser(_ data: DashboardData) -> some View {
        if let review = WeekStoryReminder.teaserReview(
            data.analytics,
            weeklyTarget: weeklyTarget,
            lastSeenWeek: lastSeenWeekStory,
            now: data.now
        ) {
            WeekStoryTeaser(review: review) {
                onAction(.openWeekStory(review.weekStart))
            } onDismiss: {
                withAnimation { lastSeenWeekStory = review.weekStart.timeIntervalSince1970 }
            }
            .transition(.opacity)
        }
    }

    /// Monats-Wrapped (AN-22) vom 1. bis 3. eines Monats für den Vormonat, bis ausgeblendet (wiederholbar).
    @ViewBuilder
    private func monthWrappedTeaser(_ data: DashboardData) -> some View {
        let calendar = data.analytics.calendar
        let month = ReviewMonth.previous(to: data.now, calendar: calendar)
        if calendar.component(.day, from: data.now) <= 3, month.id != lastSeenMonthWrapped,
           data.analytics.reviewMonths.contains(month) {
            StoryTeaserCard(
                eyebrow: String(localized: "Monats-Wrapped"),
                title: Calendar.gravity.standaloneMonthSymbols[month.month - 1],
                summary: String(localized: "Dein Monat als Story, wie Gravity Wrapped"),
                colors: [StoryTheme.blue.background, StoryTheme.violet.background],
                shape: StoryTheme.orange.background
            ) {
                onAction(.openMonthWrapped(month))
            } onDismiss: {
                withAnimation { lastSeenMonthWrapped = month.id }
            }
            .transition(.opacity)
        }
    }

    /// Deload-Hinweis (AN-13) als eine Zeile. Ausblenden gilt eine Woche.
    @ViewBuilder
    private func deloadHint(_ data: DashboardData) -> some View {
        if data.now.timeIntervalSince1970 > deloadDismissedUntil,
           let reason = data.analytics.deloadReasons(plans: plans, now: data.now).first {
            DeloadHintRow(reason: reason) {
                deloadDismissedUntil = data.now.addingTimeInterval(7 * 86_400).timeIntervalSince1970
            }
        }
    }

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .weeklyReview: WeeklyReviewView()
        case .calendar: CalendarHeatmapView()
        case .trainingTime: TrainingTimeView()
        case .muscleVolume: MuscleVolumeView()
        case .comparison: ComparisonView()
        case .gymOccupancy: GymOccupancyView(model: occupancy)
        case .milestones: MilestonesView()
        case .sleep: SleepDetailView(nights: fitness?.sleep ?? [])
        case .nutrition:
            NutritionDetailView(
                protein: fitness?.protein ?? [],
                energy: fitness?.dietaryEnergy ?? [],
                proteinGoal: Double(proteinGoal),
                energyGoal: Double(energyGoal),
                bodyWeight: measurements.last { $0.kind == .bodyWeight }?.value
            )
        case .weeklyGoal: WeeklyGoalEditorScreen()
        }
    }
}

#Preview {
    NavigationStack {
        HomeView(occupancy: PreviewOccupancyService()) { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}

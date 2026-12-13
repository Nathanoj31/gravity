import Analytics
import BodyFeature
import DesignSystem
import Domain
import ExercisesFeature
import HealthService
import HistoryFeature
import HomeFeature
import LiveActivityService
import PlansFeature
import SearchFeature
import SettingsFeature
import SwiftUI
import WorkoutFeature
import WorkoutSession

/// Wurzel der App: schwebende Pill-Navigation mit vier Tabs und rundem
/// Such-Button unten rechts (NAV-01, NAV-02), Profil-Button oben rechts (NAV-04).
/// Zum Ausprobieren gibt es zwei weitere Leisten (`TabBarStyle`): Text-Reiter und Seiten wischen.
///
/// Ab iOS 26 zeichnet `TabView` die Leiste als schwebende Liquid-Glass-Pill, und ein
/// Tab mit `role: .search` erscheint als eigener runder Button rechts daneben.
/// Läuft ein Training, schwebt darüber die „Läuft gerade“-Leiste (NAV-03).
struct RootView: View {
    @Bindable var router: AppRouter
    let container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(OnboardingView.completedKey) private var hasCompletedOnboarding = false
    @AppStorage(GtGSettings.storageKey) private var gtgSettingsData = Data()
    @AppStorage(TabBarStyle.storageKey) private var tabBarStyle = TabBarStyle.glass

    var body: some View {
        navigation
        // Live Activity und Pausen-Haptik in einer eigenen View, damit Puls und Sätze nicht die ganze App neu zeichnen.
        .background { WorkoutObservers(container: container) }
        .sheet(item: $router.presentedSheet) { sheetContent($0) }
        // Einstieg beim ersten Start (SE-06).
        .fullScreenCover(isPresented: onboardingBinding) {
            OnboardingView(
                health: container.health,
                bodyMeasurements: container.bodyMeasurements,
                notifications: container.notifications
            ) {
                hasCompletedOnboarding = true
            }
        }
        .fullScreenCover(isPresented: $router.isWorkoutPresented) {
            LiveWorkoutView(
                session: container.session,
                picker: container.exercisePicker,
                exerciseRepository: container.exercises,
                music: container.music,
                heartRate: container.heartRate
            ) {
                router.isWorkoutPresented = false
            }
        }
        // Handstand-Einheit mit Halte-Timer (Training-Tab › Zuhause).
        .fullScreenCover(isPresented: $router.isHandstandPresented) {
            HandstandSessionView(logger: HomeRoutineLogger(workouts: container.workouts, exercises: container.exercises)) { saved in
                router.isHandstandPresented = false
                if let saved {
                    container.refreshHomeWidget()
                    container.reminders.activityLogged(.handstand, at: saved.startedAt)
                }
            }
        }
        // Wochen-Rückblick als Story (Home-Karte, Sonntags-Mitteilung, gravity://woche).
        .fullScreenCover(item: $router.presentedWeekStory) { request in
            WeekStoryView(weekContaining: request.date) { router.presentedWeekStory = nil }
        }
        // Monats-Wrapped (Home-Karte in den ersten Tagen eines Monats).
        .fullScreenCover(item: $router.presentedMonthWrapped) { month in
            MonthWrappedView(month: month) { router.presentedMonthWrapped = nil }
        }
        .onChange(of: container.session.isActive, initial: true) { wasActive, isActive in
            router.hasActiveWorkout = isActive
            // Puls nur während eines Trainings abfragen.
            if isActive, let start = container.session.editor?.workout.startedAt {
                container.heartRate.start(since: start)
            } else {
                container.heartRate.stop()
            }
            // Abgeschlossenes Training nach Apple Health schreiben (DA-02).
            if wasActive && !isActive {
                container.syncHealth()
                container.refreshHomeWidget()
                // Z. B. Samstagseinheit erledigt: deren Erinnerung entfällt für heute.
                container.refreshReminders()
            }
        }
        .onOpenURL { url in
            // Rückkehr aus Spotify nach der Anmeldung, sonst Gravity-Links.
            if !container.music.handleOpenURL(url) {
                router.handle(url: url)
            }
        }
        // Kurzbefehl „Training starten“ und Check-in-Mitteilung (SY-03, SY-04).
        .onChange(of: LaunchRequests.shared.pendingStart, initial: true) { _, start in
            guard start != nil, let start = LaunchRequests.shared.consume() else { return }
            router.openWorkout(start)
        }
        .onChange(of: LaunchRequests.shared.pendingWeekStory, initial: true) { _, isPending in
            guard isPending, LaunchRequests.shared.consumeWeekStory() else { return }
            router.openWeekStory()
        }
        // Knopf „Starten“ an einer Erinnerung (Halte-Timer, Samstagseinheit, Max-Test).
        .onChange(of: LaunchRequests.shared.pendingReminderStart, initial: true) { _, kind in
            guard kind != nil, let kind = LaunchRequests.shared.consumeReminderStart() else { return }
            router.handle(.startReminder(kind))
        }
        // Neue GtG-Einstellungen sofort an Widgets, Watch und Live Activity geben; das Tagesziel gilt auch für die Erinnerung.
        .onChange(of: gtgSettingsData) {
            Task { await container.gtg.refresh() }
            container.refreshReminders()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                container.music.appWillResignActive()
                Task { await container.gtg.refresh() }
                container.refreshReminders()
                container.refreshHomeWidget()
                Task { await container.backups.runAutomaticBackupIfDue() }
            } else if phase == .active {
                container.music.appDidBecomeActive()
                Task {
                    await container.gtg.importPendingTaps()
                    await container.gtg.refresh()
                }
                container.syncHealth()
                container.refreshReminders()
            }
        }
        .task {
            // App-Start direkt in die laufende Session (NF-03, WO-22).
            if container.session.isActive {
                router.isWorkoutPresented = true
            }
            container.refreshHomeWidget()
            await container.gtg.importPendingTaps()
            await container.gtg.refresh()
            container.refreshReminders()
            await container.backups.runAutomaticBackupIfDue()
        }
    }

    /// Tabs und Leiste je nach Einstellung „Tab-Leiste“ (Runde 4, Bereich 13: A, D oder F zum Ausprobieren).
    @ViewBuilder private var navigation: some View {
        switch tabBarStyle {
        case .glass:
            TabView(selection: $router.selectedTab) {
                tabs(hidesSystemBar: false)
                Tab(value: AppTab.search, role: .search) { searchRoot }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .runningWorkoutAccessory(isActive: container.session.isActive) { runningWorkout }
        case .textTabs:
            TabView(selection: $router.selectedTab) {
                tabs(hidesSystemBar: true)
                Tab("Suche", systemImage: "magnifyingglass", value: AppTab.search) { searchRoot.toolbarVisibility(.hidden, for: .tabBar) }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: GravitySpacing.xSmall) {
                    customRunningWorkout
                    TextTabBar(items: Self.barItems, search: AppTab.search, selection: $router.selectedTab)
                }
            }
        case .pages:
            // Suche ist hier die fünfte Seite ganz rechts.
            TabView(selection: $router.selectedTab) {
                tabs(hidesSystemBar: true)
                Tab("Suche", systemImage: "magnifyingglass", value: AppTab.search) { searchRoot }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background { ScreenBackground(.overview) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: GravitySpacing.xxSmall) {
                    customRunningWorkout
                    PageDotsBar(
                        items: Self.barItems + [TabBarItem("Suche", systemImage: "magnifyingglass", value: AppTab.search)],
                        selection: $router.selectedTab
                    )
                }
            }
        }
    }

    private static var barItems: [TabBarItem<AppTab>] { [
        TabBarItem("Home", systemImage: "house.fill", value: AppTab.home),
        TabBarItem("Training", systemImage: "dumbbell.fill", value: AppTab.training),
        TabBarItem("Verlauf", systemImage: "calendar", value: AppTab.history),
        TabBarItem("Körper", systemImage: "figure.stand", value: AppTab.body),
    ] }

    @TabContentBuilder<AppTab>
    private func tabs(hidesSystemBar: Bool) -> some TabContent<AppTab> {
        let visibility: Visibility = hidesSystemBar ? .hidden : .automatic
        Tab("Home", systemImage: "house.fill", value: AppTab.home) {
            tabRoot(.home) { HomeTab(container: container, router: router) }
                .toolbarVisibility(visibility, for: .tabBar)
        }
        Tab("Training", systemImage: "dumbbell.fill", value: AppTab.training) {
            tabRoot(.training) { TrainingTab(container: container, router: router) }
                .toolbarVisibility(visibility, for: .tabBar)
        }
        Tab("Verlauf", systemImage: "calendar", value: AppTab.history) {
            tabRoot(.history) { HistoryTab(container: container, router: router) }
                .toolbarVisibility(visibility, for: .tabBar)
        }
        Tab("Körper", systemImage: "figure.stand", value: AppTab.body) {
            tabRoot(.body) { BodyTab(container: container) }
                .toolbarVisibility(visibility, for: .tabBar)
        }
    }

    private var searchRoot: some View {
        NavigationStack(path: router.path(for: .search)) {
            SearchView { router.handle($0) }
                .navigationDestination(for: AppDestination.self) { destination($0) }
        }
    }

    private var runningWorkout: some View {
        RunningWorkoutAccessory(session: container.session) { router.openWorkout() }
    }

    /// „Läuft gerade“-Leiste über einer eigenen Tab-Leiste (die System-Leiste ist dort ausgeblendet).
    @ViewBuilder private var customRunningWorkout: some View {
        if container.session.isActive {
            runningWorkout
                .frame(height: 48)
                .background(GravityColor.surface, in: .capsule)
                .overlay(Capsule().strokeBorder(GravityColor.gridLine))
                .padding(.horizontal, GravitySpacing.screenHorizontal)
        }
    }

    private var onboardingBinding: Binding<Bool> {
        Binding { !hasCompletedOnboarding && !router.isWorkoutPresented } set: { _ in }
    }

    /// Navigations-Stack eines Tabs mit dem Profil-Button oben rechts.
    private func tabRoot<Content: View>(_ tab: AppTab, @ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack(path: router.path(for: tab)) {
            content()
                .navigationDestination(for: AppDestination.self) { destination($0) }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            router.navigate(to: .settings)
                        } label: {
                            // Nur das weiße Symbol, ohne Fläche (Jonathan 11.12.2026).
                            ProfileAvatar(size: 30, style: .plain)
                        }
                        .buttonStyle(.plain)
                        .tint(GravityColor.textPrimary)
                        .accessibilityLabel("Profil und Einstellungen")
                    }
                    // iOS 26 legt sonst eine Glas-Kapsel (die „Box“) um den Knopf.
                    .sharedBackgroundVisibility(.hidden)
                }
        }
    }
}

// MARK: - Ziele und Sheets

extension RootView {
    @ViewBuilder
    func destination(_ destination: AppDestination) -> some View {
        switch destination {
        case .exercises:
            ExerciseListView(repository: container.exercises)
        case .skills:
            SkillTreeView(repository: container.exercises, canStartMaxTest: !container.session.isActive) {
                router.openWorkout(.maxTest)
            }
        case .goals:
            GoalsView(repository: container.exercises)
        case .exercise(let id):
            if let exercise = try? container.exercises.exercise(withID: id) {
                ExerciseDetailView(exercise: exercise, repository: container.exercises)
            }
        case .workout(let id):
            if let workout = try? container.workouts.workout(withID: id) {
                WorkoutDetailView(
                    workout: workout,
                    repository: container.workouts,
                    loadHealthMetrics: { await container.health.metrics(for: $0) },
                    onAction: { container.handle($0, router: router) }
                )
            }
        }
    }

    @ViewBuilder
    func sheetContent(_ sheet: AppSheet) -> some View {
        switch sheet {
        case .settings:
            NavigationStack {
                SettingsView(
                    info: container.settingsInfo,
                    backups: container.backups,
                    health: container.health,
                    checkIn: container.checkIn,
                    session: container.session,
                    music: container.music,
                    bodyMeasurements: container.bodyMeasurements,
                    notifications: container.notifications,
                    reminders: container.reminders
                ) {
                    // Nach dem Einspielen zeigen offene Seiten evtl. gelöschte Objekte: Stacks leeren.
                    router.resetNavigation()
                    container.session.resume()
                }
            }
            .gravitySheet()
        case .startWorkout(let start):
            StartWorkoutView(session: container.session, blueprint: container.blueprint(for: start), music: container.music) {
                router.isWorkoutPresented = true
            }
        case .addPastWorkout:
            AddPastWorkoutView(repository: container.workouts, sources: container.pastWorkoutSources()) { workout, source in
                container.prefill(workout, from: source)
                router.present(.editWorkout(workout.id))
            }
        case .editWorkout(let id):
            if let workout = try? container.workouts.workout(withID: id) {
                PastWorkoutEditorHost(editor: container.pastWorkoutEditor(for: workout), container: container)
            }
        }
    }
}

/// Hält den Editor eines nachgetragenen Trainings, solange das Sheet offen ist.
private struct PastWorkoutEditorHost: View {
    @State private var editor: WorkoutEditor
    let container: AppContainer

    init(editor: WorkoutEditor, container: AppContainer) {
        _editor = State(initialValue: editor)
        self.container = container
    }

    var body: some View {
        PastWorkoutEditorView(editor: editor, picker: container.exercisePicker, exerciseRepository: container.exercises)
    }
}

private extension View {
    /// „Läuft gerade“-Leiste über der Tab-Leiste (NAV-03), nur während eines Trainings.
    @ViewBuilder
    func runningWorkoutAccessory<Accessory: View>(isActive: Bool, @ViewBuilder content: () -> Accessory) -> some View {
        let accessory = content()
        if #available(iOS 26.2, *) {
            tabViewBottomAccessory(isEnabled: isActive) { accessory }
        } else if isActive {
            tabViewBottomAccessory { accessory }
        } else {
            self
        }
    }
}

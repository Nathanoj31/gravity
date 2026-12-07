import BodyFeature
import DesignSystem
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
///
/// Ab iOS 26 zeichnet `TabView` die Leiste als schwebende Liquid-Glass-Pill, und ein
/// Tab mit `role: .search` erscheint als eigener runder Button rechts daneben.
/// Läuft ein Training, schwebt darüber die „Läuft gerade“-Leiste (NAV-03).
struct RootView: View {
    @Bindable var router: AppRouter
    let container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(OnboardingView.completedKey) private var hasCompletedOnboarding = false

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house.fill", value: AppTab.home) {
                tabRoot(.home) {
                    HomeView(
                        occupancy: container.occupancy,
                        loadFitness: { await container.health.fitnessData(for: $0) },
                        onAction: { router.handle($0) }
                    )
                }
            }
            Tab("Training", systemImage: "dumbbell.fill", value: AppTab.training) {
                tabRoot(.training) {
                    TrainingView(
                        hasActiveWorkout: container.session.isActive,
                        repository: container.plans,
                        exerciseRepository: container.exercises,
                        library: container.exerciseLibrary
                    ) { router.handle($0) }
                }
            }
            Tab("Verlauf", systemImage: "chart.bar.xaxis", value: AppTab.history) {
                tabRoot(.history) {
                    HistoryView(repository: container.workouts) { action in
                        if case .workout(let detail) = action {
                            handleWorkoutDetail(detail)
                        } else {
                            router.handle(action)
                        }
                    }
                }
            }
            Tab("Körper", systemImage: "figure.stand", value: AppTab.body) {
                tabRoot(.body) {
                    BodyView(measurements: container.bodyMeasurements, painNotes: container.painNotes) {
                        syncHealth()
                    }
                }
            }
            Tab(value: AppTab.search, role: .search) {
                NavigationStack(path: router.path(for: .search)) {
                    SearchView { router.handle($0) }
                        .navigationDestination(for: AppDestination.self) { destination($0) }
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .runningWorkoutAccessory(isActive: container.session.isActive) {
            RunningWorkoutAccessory(session: container.session) { router.openWorkout() }
        }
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
        .gravityHaptic(.restFinished, trigger: container.session.restFinishedCount)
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
                syncHealth()
            }
        }
        .onOpenURL { url in
            // Rückkehr aus Spotify nach der Anmeldung, sonst Gravity-Links.
            if !container.music.handleOpenURL(url) {
                router.handle(url: url)
            }
        }
        // Live Activity nur bei Zustandswechseln aktualisieren (SY-01, SY-02).
        .onChange(
            of: WorkoutActivityMapper.snapshot(for: container.session, heartRate: container.heartRate.latest),
            initial: true
        ) { _, snapshot in
            container.liveActivity.sync(snapshot)
        }
        // Kurzbefehl „Training starten“ und Check-in-Mitteilung (SY-03, SY-04).
        .onChange(of: LaunchRequests.shared.pendingStart, initial: true) { _, start in
            guard start != nil, let start = LaunchRequests.shared.consume() else { return }
            router.openWorkout(start)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                container.music.appWillResignActive()
                Task { await container.backups.runAutomaticBackupIfDue() }
            } else if phase == .active {
                container.music.appDidBecomeActive()
                syncHealth()
            }
        }
        .task {
            // App-Start direkt in die laufende Session (NF-03, WO-22).
            if container.session.isActive {
                router.isWorkoutPresented = true
            }
            await container.backups.runAutomaticBackupIfDue()
        }
    }

    private var onboardingBinding: Binding<Bool> {
        Binding { !hasCompletedOnboarding && !router.isWorkoutPresented } set: { _ in }
    }

    /// Gleicht mit Apple Health ab, falls eingeschaltet (DA-02, DA-03). Ohne Freigabe passiert nichts.
    private func syncHealth() {
        Task { await container.health.sync() }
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
                            Image(systemName: "person.crop.circle")
                        }
                        .tint(GravityColor.textPrimary)
                        .accessibilityLabel("Einstellungen")
                    }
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
                    onAction: handleWorkoutDetail
                )
            }
        }
    }

    /// Vorlagen speichert der Container, alles andere setzt der Router um.
    private func handleWorkoutDetail(_ action: WorkoutDetailAction) {
        if case .saveTemplate(let workout, let name) = action {
            container.saveTemplate(from: workout, named: name)
        } else {
            router.handle(action)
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
                    notifications: container.notifications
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
            AddPastWorkoutView(repository: container.workouts) {
                router.present(.editWorkout($0.id))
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

import Analytics
import DataTransfer
import DesignSystem
import Domain
import ExercisesFeature
import Foundation
import GymOccupancyService
import HealthService
import HistoryFeature
import LiveActivityService
import LocationService
import MusicService
import NotificationService
import Persistence
import SettingsFeature
import SwiftData
import SwiftUI
import WatchLink
import WorkoutFeature
import WorkoutSession

/// Erzeugt Datenbank, Repositories und Services und steckt sie zusammen
/// (Dependency Injection, architecture.md Abschnitt 2.1).
///
/// Features kennen nur die Protokolle. Der Container reicht die konkreten
/// Implementierungen über den `RootView` an die Feature-Views weiter.
@MainActor
final class AppContainer {
    let modelContainer: ModelContainer
    let isCloudSyncEnabled: Bool

    let exercises: any ExerciseRepository
    let workouts: any WorkoutRepository
    let bodyMeasurements: any BodyMeasurementRepository
    let plans: any PlanRepository
    let painNotes: any PainNoteRepository
    let session: WorkoutSessionController
    let notifications: any NotificationScheduling
    /// Lokale Erinnerungen mit Uhrzeit (Handstand, GtG, Creatin …), Einstellungen → Erinnerungen.
    let reminders = ReminderCenter()
    let backups: FileBackupManager
    let health: HealthSyncManager
    let occupancy: any GymOccupancyProviding = FitnessFirstOccupancyService(store: .appGroup)
    /// Öffnungszeiten inkl. Feiertagen von der Clubseite (Home, Erinnerung „Gym schließt früher“).
    let openingHours: any GymOpeningHoursProviding = FitnessFirstOpeningHoursService(suiteName: FitnessFirstStore.appGroup.suiteName)
    let checkIn: any CheckInReminding = LocationCheckInReminder()
    let liveActivity: any LiveActivityControlling = ActivityKitLiveActivityController()
    let music: any MusicControlling = AppContainer.makeMusicController()
    /// Puls von der Apple Watch für Live-Workout und Live Activity.
    let heartRate: any HeartRateMonitoring = HealthKitHeartRateMonitor()
    /// Verbindung zur Gravity-App auf der Apple Watch.
    let watch = WatchConnector()
    /// Laufende Aktualisierung des Watch-Dashboards (WatchDashboardSync).
    var watchDashboardTask: Task<Void, Never>?
    /// GtG „+1 Satz“ aus App, Widgets, Live Activity und Watch.
    private(set) lazy var gtg = GtGCoordinator(
        logger: GtGLogger(
            context: modelContainer.mainContext,
            workouts: workouts,
            exercises: exercises,
            bodyMeasurements: bodyMeasurements
        ),
        watch: watch,
        isWorkoutActive: { [weak self] in self?.session.isActive ?? false }
    )

    /// Öffnet die Datenbank und baut alles darauf auf. Wirft, wenn die Datenbank nicht startet;
    /// dann zeigt `GravityApp` den Rettungsbildschirm (`DatabaseRescueView`) statt abzustürzen.
    static func open() throws -> AppContainer {
        let result = try GravityModelContainer.makeForApp(cloudSync: isCloudSyncConfigured)
        return AppContainer(modelContainer: result.container, isCloudSyncEnabled: result.isCloudSyncEnabled)
    }

    private init(modelContainer: ModelContainer, isCloudSyncEnabled: Bool) {
        self.modelContainer = modelContainer
        self.isCloudSyncEnabled = isCloudSyncEnabled

        let context = modelContainer.mainContext
        // Auswertungen merken sich ihr Ergebnis, bis sich der abgeschlossene Verlauf ändert (AnalyticsCache).
        WorkoutHistoryRevision.shared.observe(context)
        // Wochenziel mit Zuhause-Bausteinen einmal festschreiben, damit es ab dieser Woche gilt.
        WeeklyGoalPlan.persistIfMissing()
        exercises = SwiftDataExerciseRepository(context: context)
        workouts = SwiftDataWorkoutRepository(context: context)
        bodyMeasurements = SwiftDataBodyMeasurementRepository(context: context)
        plans = SwiftDataPlanRepository(context: context)
        painNotes = SwiftDataPainNoteRepository(context: context)
        health = HealthSyncManager(context: context, store: HealthKitStore())
        let notifications = UserNotificationScheduler()
        self.notifications = notifications
        let session = WorkoutSessionController(
            workouts: workouts,
            bodyMeasurements: bodyMeasurements,
            notifications: notifications,
            restStore: UserDefaultsRestTimerStore()
        )
        session.apply(TrainingSettings.load())
        self.session = session

        backups = FileBackupManager(
            context: context,
            appVersion: Self.appVersion,
            isWorkoutActive: { session.isActive }
        )

        seedBuiltInExercisesIfNeeded()
        session.resume()

        connectCommands(session: session)
        connectReminders()
    }

    /// Angaben von außen für die Erinnerungen und die Knöpfe ihrer Mitteilungen.
    private func connectReminders() {
        Self.migrateMaxTestIntervalIfNeeded()
        HomeCalisthenicsSwitch.migrateIfNeeded(reminders: reminders)
        let exercises = exercises
        let workouts = workouts
        let health = health
        let reminders = reminders
        reminders.maxTestDue = {
            MaxTestSupport.nextDue(exercises: (try? exercises.exercises(includeArchived: true)) ?? [])
        }
        reminders.gtgDailyTarget = { GtGSettings.load().setsPerDay }
        reminders.proteinToday = {
            guard let grams = await health.proteinToday() else { return nil }
            return ProteinStatus(grams: grams, goal: NutritionGoals.proteinGoal())
        }
        reminders.completedToday = { Self.remindersCompletedToday(workouts: workouts) }
        let plans = plans
        let openingHours = openingHours
        reminders.gymShortDays = {
            // Stiller Fehler: Ohne lesbare Clubseite gibt es einfach keinen Hinweis.
            guard let hours = await openingHours.openingHours(forceRefresh: false) else { return [] }
            return GymShortDays.upcoming(
                hours: hours,
                plans: (try? plans.plans()) ?? [],
                recentWorkouts: (try? workouts.recentWorkouts(limit: 30)) ?? []
            )
        }
        reminders.wakeUpToday = { await health.wakeUpToday() }
        // Neue Schlafdaten wecken die App auch im Hintergrund: Erinnerungen „nach dem Aufwachen“ neu planen.
        health.observeSleep { await reminders.refresh() }
        let gtgLogger = gtg.logger
        reminders.gtgSetTimes = { gtgLogger.progress(on: $0).setTimes }
        gtg.onSetLogged = { reminders.activityLogged(.gtg, at: $0) }
        gtg.onSetUndone = { reminders.activityUndone(.gtg, on: $0) }
        gtg.plannedTimes = { reminders.times(of: .gtg, on: $0) }
        ReminderResponses.handler = { actionIdentifier, kind in
            if await reminders.handleAction(actionIdentifier, kind: kind) {
                LaunchRequests.shared.requestReminderStart(kind)
            }
        }
    }

    /// Heute gespeicherte Zuhause-Einheiten, die eine Erinnerung erledigen.
    private static func remindersCompletedToday(workouts: any WorkoutRepository) -> Set<ReminderKind> {
        let today = ((try? workouts.recentWorkouts(limit: 30)) ?? []).filter {
            $0.endedAt != nil && Calendar.current.isDateInToday($0.startedAt)
        }
        var kinds: Set<ReminderKind> = []
        if today.contains(where: { $0.routineID == HomeRoutine.handstand.id }) { kinds.insert(.handstand) }
        if today.contains(where: { $0.routineID == HomeRoutine.saturday.id }) { kinds.insert(.saturdaySession) }
        return kinds
    }

    /// Jonathan will den Max-Test alle 5 statt 6 Wochen (10.12.2026). Einmalig, danach gilt seine Einstellung.
    private static func migrateMaxTestIntervalIfNeeded() {
        let defaults = UserDefaults.standard
        let key = "reminders.maxTestIntervalMigrated"
        guard !defaults.bool(forKey: key) else { return }
        if defaults.object(forKey: MaxTestReminder.intervalKey) as? Int == 6 {
            defaults.set(MaxTestReminder.defaultIntervalWeeks, forKey: MaxTestReminder.intervalKey)
        }
        defaults.set(true, forKey: key)
    }

    /// Kurzbefehle, Live-Activity-Buttons (SY-02, SY-03) und Befehle von der Watch (WA-02 bis WA-04).
    private func connectCommands(session: WorkoutSessionController) {
        IntentDataSource.plans = plans
        let heartRate = heartRate
        let liveActivity = liveActivity
        WorkoutActivityCommands.handler = { command in
            switch command {
            case .completeSet: session.completeNextSet()
            case .skipRest: session.skipRest()
            case .extendRest: session.adjustRest(by: RestTimer.adjustmentStep)
            case .adjustReps(let delta): session.editor?.adjustRepsOfNextSet(by: delta)
            }
            // Im Hintergrund zeichnet SwiftUI nicht neu: Den neuen Stand (z. B. die Pause nach dem Haken)
            // direkt an die Live Activity geben, bevor iOS die App wieder anhält.
            await liveActivity.syncNow(WorkoutActivityMapper.snapshot(
                for: session,
                heartRate: heartRate.latest,
                activeEnergy: heartRate.activeEnergy
            ))
        }
        let gtg = gtg
        // GtG-Knöpfe in Widgets und Live Activity (`LogGtGSetIntent`, `UndoGtGSetIntent`).
        GtGCommands.handler = { command in
            await gtg.handle(command)
        }
        connectWatch(session: session)
    }

    /// Befehle von der Watch: Training, Puls, GtG und Start eines Plan-Tags.
    private func connectWatch(session: WorkoutSessionController) {
        let heartRate = heartRate
        let gtg = gtg
        watch.onCommand = { [weak self] command in
            switch command {
            case .completeSet, .skipRest, .extendRest, .startExercise:
                Self.handleWorkout(command, session: session)
            case let .heartRate(beatsPerMinute, date): heartRate.receive(HeartRateReading(beatsPerMinute: beatsPerMinute, date: date))
            case .activeEnergy(let kilocalories): heartRate.receiveEnergy(kilocalories)
            case .requestState:
                Task { await gtg.handle(watch: command) }
                self?.refreshWatchDashboard()
            case .logGtGSet, .undoGtGSet: Task { await gtg.handle(watch: command) }
            case .startPlanDay(let id): self?.startWorkoutFromWatch(planDayID: id)
            }
        }
        watch.activate()
    }

    /// Watch-Befehle, die das laufende Training ändern.
    private static func handleWorkout(_ command: WatchCommand, session: WorkoutSessionController) {
        switch command {
        case let .completeSet(setID, load, reps): session.editor?.completeSet(id: setID, load: load, reps: reps)
        case .skipRest: session.skipRest()
        case .extendRest: session.adjustRest(by: RestTimer.adjustmentStep)
        case .startExercise(let id): session.editor?.startNow(entryID: id)
        default: break
        }
    }

    /// iCloud-Sync ist eingeschaltet, wenn `GRAVITY_ICLOUD = YES` in Config/Local.xcconfig steht.
    /// Standard ist aus, damit die App mit einem kostenlosen Personal Team signiert werden kann.
    #if ICLOUD_SYNC
    private static let isCloudSyncConfigured = true
    #else
    private static let isCloudSyncConfigured = false
    #endif

    var settingsInfo: SettingsInfo {
        SettingsInfo(appVersion: Self.appVersion, isCloudSyncEnabled: isCloudSyncEnabled)
    }

    static var appVersion: String {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }

    /// Spotify-Steuerung mit der Client-ID aus Base.xcconfig (WO-23).
    /// Fehlt sie, öffnet der Musik-Bereich nur die Spotify-App.
    private static func makeMusicController() -> any MusicControlling {
        let clientID = (Bundle.main.object(forInfoDictionaryKey: "SpotifyClientID") as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        guard !clientID.isEmpty, let redirectURL = URL(string: "gravity://spotify-login-callback") else {
            return SpotifyLinkController()
        }
        return SpotifyRemoteController(clientID: clientID, redirectURL: redirectURL)
    }

    /// Übungsauswahl aus dem ExercisesFeature für das WorkoutFeature.
    var exercisePicker: ExercisePickerProvider {
        ExercisePickerProvider { [exercises] onPick in
            AnyView(ExercisePickerView(repository: exercises, onPick: onPick))
        }
    }

    /// Übungsbibliothek mit Mehrfachauswahl für den Plan-Builder (PlansFeature).
    var exerciseLibrary: PickerProvider<[Exercise]> {
        PickerProvider { [exercises] onPick in
            AnyView(ExerciseLibraryView(repository: exercises, mode: .multiple, onPick: onPick))
        }
    }

    /// Vorlage für den Start aus Plan-Tag, Vorlage oder Verlauf (PL-01, PL-04).
    func blueprint(for start: WorkoutStart) -> WorkoutBlueprint? {
        switch start {
        case .free:
            return nil
        case .planDay(let id):
            guard let day = try? plans.planDay(withID: id) else { return nil }
            return WorkoutBlueprint(day: day)
        case .template(let id):
            guard let template = try? plans.template(withID: id) else { return nil }
            return WorkoutBlueprint(template: template)
        case .repeatWorkout(let id):
            guard let workout = try? workouts.workout(withID: id) else { return nil }
            return WorkoutBlueprint(repeating: workout)
        case .maxTest:
            let all = (try? exercises.exercises(includeArchived: false)) ?? []
            return WorkoutBlueprint(maxTest: MaxTestSupport.exercises(from: all))
        case .homeRoutine(let id):
            let routine = HomeRoutine.builtIn.first { $0.id == id } ?? HomeRoutine(id: id, name: id.capitalized)
            // Gibt es eine Vorlage mit passendem Namen (z. B. „Samstag“), übernimmt die Einheit deren Übungen.
            let keyword = routine.id == HomeRoutine.saturday.id ? "samstag" : routine.name.lowercased()
            let template = ((try? plans.templates()) ?? []).first { $0.name.lowercased().contains(keyword) }
            return WorkoutBlueprint(homeRoutine: routine, template: template)
        }
    }

    /// Plant alle Erinnerungen neu (auch den Max-Test, CA-09), z. B. beim Öffnen und Schließen der App.
    func refreshReminders() {
        Task { await reminders.refresh() }
    }

    /// Speichert ein Training als Vorlage (PL-04). Fehler sind hier unkritisch: Die Vorlage fehlt dann nur.
    func saveTemplate(from workout: Workout, named name: String) {
        _ = try? plans.createTemplate(named: name.isEmpty ? workout.displayTitle : name, from: workout)
    }

    /// Editor für ein abgeschlossenes oder nachgetragenes Training (WO-21).
    func pastWorkoutEditor(for workout: Workout) -> WorkoutEditor {
        WorkoutEditor(workout: workout, mode: .past, workouts: workouts, bodyMeasurements: bodyMeasurements)
    }

    /// Vorlagen fürs Nachtragen (WO-21): zuerst der nächste Tag des zuletzt genutzten Plans, dann dessen übrige
    /// Tage und die Tage weiterer Pläne, danach die letzten Trainings mit Übungen.
    func pastWorkoutSources() -> [PastWorkoutSource] {
        var result: [PastWorkoutSource] = []
        let allPlans = (try? plans.plans()) ?? []
        for (index, plan) in allPlans.enumerated() {
            var days = plan.orderedDays
            if index == 0, let next = plans.nextDay(of: plan), let position = days.firstIndex(where: { $0.id == next.id }) {
                days.insert(days.remove(at: position), at: 0)
            }
            let showsPlanName = allPlans.count > 1
            result += days.map { day in
                PastWorkoutSource(kind: .planDay(day.id), title: showsPlanName ? "\(plan.name) · \(day.name)" : day.name)
            }
        }
        let recent = ((try? workouts.recentWorkouts(limit: 12)) ?? []).filter { !$0.orderedExercises.isEmpty }.prefix(5)
        result += recent.map { workout in
            let date = workout.startedAt.formatted(.dateTime.day().month(.abbreviated))
            return PastWorkoutSource(kind: .repeatWorkout(workout.id), title: "\(workout.displayTitle) · \(date)")
        }
        return result
    }

    /// Übernimmt Übungen und Sätze der gewählten Vorlage in ein gerade nachgetragenes Training.
    func prefill(_ workout: Workout, from source: PastWorkoutSource.Kind?) {
        let start: WorkoutStart? = switch source {
        case .planDay(let id): .planDay(id)
        case .repeatWorkout(let id): .repeatWorkout(id)
        case nil: nil
        }
        guard let start, let blueprint = blueprint(for: start) else { return }
        pastWorkoutEditor(for: workout).apply(blueprint)
    }

    /// Legt die mitgelieferte Grundliste an (EX-02), einmal pro Katalog-Version.
    /// Archivierte Grundübungen bleiben archiviert, gelöschte kommen erst mit einer neuen Version wieder.
    private func seedBuiltInExercisesIfNeeded() {
        let key = "builtInExerciseCatalogVersion"
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: key) < BuiltInExerciseCatalog.version else { return }
        do {
            try exercises.seedBuiltInExercises(BuiltInExerciseCatalog.all)
            // Stufen der Skill-Progressionen an die Übungen hängen, auch an schon vorhandene wie „Klimmzüge“ (CA-01).
            let stages = SkillCatalog.all.flatMap(\.stages)
            try exercises.linkSkillStages(Dictionary(stages.map { ($0.name, $0.id) }) { first, _ in first })
            defaults.set(BuiltInExerciseCatalog.version, forKey: key)
        } catch {
            // Beim nächsten Start erneut versuchen; die App bleibt ohne Grundliste nutzbar.
        }
    }
}

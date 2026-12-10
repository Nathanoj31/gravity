import Analytics
import DataTransfer
import DesignSystem
import Domain
import GymOccupancyService
import HealthService
import LocationService
import MusicService
import NotificationService
import Persistence
import SwiftUI
import WorkoutSession

/// Angaben, die das App-Target für die Einstellungen bereitstellt.
public struct SettingsInfo: Sendable {
    public let appVersion: String
    public let isCloudSyncEnabled: Bool

    public init(appVersion: String, isCloudSyncEnabled: Bool) {
        self.appVersion = appVersion
        self.isCloudSyncEnabled = isCloudSyncEnabled
    }
}

/// Einstellungen, erreichbar über den Profil-Button oben rechts (NAV-04).
///
/// Aufbau wie bei Bevel: oben eine Karte mit Version und Verbindungsstatus, darunter Menüpunkte
/// mit vollen Farbsymbolen, die je eine Unterseite öffnen. Dienste außerhalb von Gravity
/// (Apple Health, Spotify, Gym) stehen nur unter „Verbindungen“ und heißen überall gleich.
public struct SettingsView: View {
    private let info: SettingsInfo
    private let backups: any BackupManaging
    private let health: HealthSyncManager
    private let checkIn: any CheckInReminding
    private let session: WorkoutSessionController
    private let music: any MusicControlling
    private let bodyMeasurements: any BodyMeasurementRepository
    private let notifications: any NotificationScheduling
    private let reminders: ReminderCenter
    private let onRestored: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingIntro = false
    @State private var trainingSettings = TrainingSettings.load()
    @AppStorage(GravityUnits.weightKey) private var weightUnit = DesignSystem.WeightUnit.kilograms
    @AppStorage(GravityUnits.distanceKey) private var distanceUnit = DesignSystem.DistanceUnit.kilometers
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(WeeklyGoalPlan.storageKey) private var goalStorage = ""
    @AppStorage(GymBag.storageKey) private var bagData = Data()
    @AppStorage(GymSettings.isOccupancyEnabledKey) private var showsOccupancy = true
    @AppStorage(GtGSettings.storageKey) private var gtgData = Data()

    /// - Parameter onRestored: Wird nach dem Einspielen eines Backups aufgerufen, damit die App
    ///   Navigation und laufendes Training neu lädt.
    public init(
        info: SettingsInfo,
        backups: any BackupManaging,
        health: HealthSyncManager,
        checkIn: any CheckInReminding,
        session: WorkoutSessionController,
        music: any MusicControlling,
        bodyMeasurements: any BodyMeasurementRepository,
        notifications: any NotificationScheduling,
        reminders: ReminderCenter,
        onRestored: @escaping () -> Void
    ) {
        self.info = info
        self.backups = backups
        self.health = health
        self.checkIn = checkIn
        self.session = session
        self.music = music
        self.bodyMeasurements = bodyMeasurements
        self.notifications = notifications
        self.reminders = reminders
        self.onRestored = onRestored
    }

    public var body: some View {
        GravityScreen("Einstellungen") {
            NavigationLink {
                page("Profil") {
                    AboutSection(info: info) { isShowingIntro = true }
                }
            } label: {
                SettingsHeader(
                    info: info,
                    isHealthEnabled: health.isEnabled,
                    musicServiceName: music.serviceName,
                    isMusicConnected: music.state.isConnected
                )
            }
            .buttonStyle(.plain)

            // Jede Zeile zeigt rechts ihren aktuellen Stand (Variante 11A vom 09.12.2026),
            // Verbindungen mit Statuspunkt (Variante 14C).
            GravityPanel("Allgemein") {
                link("Darstellung", value: unitsSummary, systemImage: "circle.lefthalf.filled", tint: GravityColor.occupancy) {
                    PreferencesSection()
                }
                link("Training", value: weeklyTargetSummary, systemImage: "dumbbell.fill", tint: GravityColor.Data.strength) {
                    WorkoutPreferencesSection()
                }
                link("Erinnerungen", value: remindersSummary, systemImage: "bell.fill", tint: GravityColor.highlight) {
                    RemindersSection(reminders: reminders, notifications: notifications)
                }
                link("Pausen", value: restSummary, systemImage: "timer", tint: GravityColor.strength) {
                    RestSettingsSection(session: session)
                }
                link("GtG", value: gtgSummary, systemImage: "plus.circle.fill", tint: GravityColor.Data.strength) {
                    GtGSection()
                }
                link("Gym-Tasche", value: bagSummary, systemImage: "bag.fill", tint: GravityColor.cardio) {
                    GymBagSection()
                }
                link("Plattenrechner", value: barSummary, systemImage: "circle.circle.fill", tint: GravityColor.body) {
                    PlateSettingsSection(session: session)
                }
            }

            GravityPanel("Verbindungen") {
                link(
                    "Apple Health",
                    value: health.isEnabled ? String(localized: "An") : String(localized: "Aus"),
                    status: health.isEnabled,
                    systemImage: "heart.fill",
                    tint: Color(hex: 0xFF375F)
                ) {
                    HealthSection(health: health)
                }
                link(
                    music.serviceName,
                    value: music.state.isConnected ? String(localized: "Verbunden") : String(localized: "Nicht verbunden"),
                    status: music.state.isConnected,
                    systemImage: "music.note",
                    tint: GravityColor.recovery
                ) {
                    MusicSection(music: music)
                }
                link(
                    "Gym",
                    value: showsOccupancy ? String(localized: "Auslastung an") : String(localized: "Auslastung aus"),
                    status: showsOccupancy,
                    systemImage: "building.2.fill",
                    tint: GravityColor.cardio
                ) {
                    GymSection(checkIn: checkIn)
                }
            }

            GravityPanel("Daten") {
                link("Datensicherung", value: backupSummary, systemImage: "externaldrive.fill", tint: GravityColor.body) {
                    BackupSection(backups: backups, onRestored: onRestored)
                }
                PanelButtonRow(
                    title: "Intro erneut abspielen",
                    systemImage: "sparkles",
                    tint: GravityColor.highlight
                ) {
                    isShowingIntro = true
                }
            }
        }
        .onAppear { trainingSettings = TrainingSettings.load() }
        .panelIconStyle(.filled)
        .toolbar {
            CloseToolbarItem { dismiss() }
        }
        // Intro erneut abspielen: dieselbe Einführung wie beim ersten Start, jederzeit schließbar.
        .fullScreenCover(isPresented: $isShowingIntro) {
            OnboardingView(
                health: health,
                bodyMeasurements: bodyMeasurements,
                notifications: notifications,
                isReplay: true
            ) {
                isShowingIntro = false
            }
        }
    }

    /// Menüpunkt mit vollem Farbsymbol, der eine Unterseite öffnet (wie bei Bevel).
    /// Menüzeile mit aktuellem Stand rechts. `status` färbt den Stand grün (an) oder grau (aus) mit Punkt davor.
    private func link<Page: View>(
        _ title: String,
        value: String? = nil,
        status: Bool? = nil,
        systemImage: String,
        tint: Color,
        @ViewBuilder content: @escaping () -> Page
    ) -> some View {
        PanelLinkRow(
            title: title,
            value: value,
            valueColor: status.map { $0 ? GravityColor.Status.success : GravityColor.textTertiary },
            systemImage: systemImage,
            tint: tint
        ) {
            page(title, content: content)
        }
    }

    private var unitsSummary: String {
        "\(weightUnit.symbol) · \(distanceUnit.symbol)"
    }

    private var remindersSummary: String {
        let count = reminders.settings.all.filter(\.isEnabled).count
        return count == 0 ? String(localized: "Aus") : String(localized: "\(count) an")
    }

    private var weeklyTargetSummary: String {
        let plan = WeeklyGoalPlan(storage: goalStorage, legacyGymTarget: weeklyTarget)
        let home = plan.activeRows.filter { !$0.activity.isGym }.reduce(0) { $0 + $1.target }
        return home > 0
            ? String(localized: "\(plan.gymTarget) Gym + \(home) zuhause")
            : String(localized: "Ziel \(plan.gymTarget)/Woche")
    }

    /// Standard-Pause für Grundübungen als Richtwert.
    private var restSummary: String {
        GravityFormat.clock(TimeInterval(trainingSettings.compoundRestSeconds))
    }

    private var barSummary: String {
        String(localized: "Stange \(GravityFormat.weight(trainingSettings.barWeight))")
    }

    private var bagSummary: String {
        let count = GymBag(data: bagData).items.count
        return count == 0 ? String(localized: "Leer") : GravityFormat.count(count, String(localized: "Ding"), String(localized: "Dinge"))
    }

    /// „5 × 5 Klimmzüge“ bzw. „Aus“.
    private var gtgSummary: String {
        let settings = gtgData.isEmpty ? GtGSettings.load() : GtGSettings(data: gtgData)
        guard settings.isEnabled else { return String(localized: "Aus") }
        return "\(settings.setsPerDay) × \(settings.repsPerSet) \(settings.exerciseName)"
    }

    private var backupSummary: String? {
        guard let last = backups.lastAutomaticBackup else {
            return backups.isAutomaticBackupEnabled ? nil : String(localized: "Aus")
        }
        return last.formatted(.relative(presentation: .named))
    }

    private func page<Page: View>(_ title: String, @ViewBuilder content: () -> Page) -> some View {
        DetailScreen(title) {
            content()
        }
        .panelIconStyle(.tinted)
        .scrollDismissesKeyboard(.interactively)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    NavigationStack {
        SettingsView(
            info: SettingsInfo(appVersion: "0.1.0 (1)", isCloudSyncEnabled: false),
            backups: PreviewBackupManager(lastAutomaticBackup: .now),
            health: HealthSyncManager(context: container.mainContext, store: PreviewHealthStore()),
            checkIn: PreviewCheckInReminder(),
            session: WorkoutSessionController(
                workouts: SwiftDataWorkoutRepository(context: container.mainContext),
                bodyMeasurements: SwiftDataBodyMeasurementRepository(context: container.mainContext),
                notifications: PreviewNotificationScheduler(),
                restStore: InMemoryRestTimerStore()
            ),
            music: PreviewMusicController(),
            bodyMeasurements: SwiftDataBodyMeasurementRepository(context: container.mainContext),
            notifications: PreviewNotificationScheduler(),
            reminders: ReminderCenter(store: InMemoryReminderStore(), notifier: PreviewReminderNotifier()),
            onRestored: {}
        )
    }
    .gravityTheme()
}

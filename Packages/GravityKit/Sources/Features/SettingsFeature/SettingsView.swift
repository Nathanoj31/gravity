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
/// Oben eine Karte mit Version und Verbindungsstatus, darunter Menüpunkte (je nach Listen-Stil
/// als Zeilen oder Kacheln), die je eine Unterseite öffnen. Dienste außerhalb von Gravity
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
    @Environment(\.listRowStyle) private var listRowStyle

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
            // Verbindungen mit Statuspunkt (Variante 14C). Listen-Stil F: dieselben Punkte als Kacheln.
            menuSection("Allgemein", generalEntries)
            menuSection("Verbindungen", connectionEntries)
            menuSection("Daten", dataEntries)
        }
        .onAppear { trainingSettings = TrainingSettings.load() }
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

    // MARK: Menü

    /// Ein Menüpunkt der Startseite: öffnet eine Unterseite oder löst eine Aktion aus.
    private struct MenuEntry: Identifiable {
        enum Target {
            case page(AnyView)
            case action(() -> Void)
        }

        let title: String
        var value: String?
        /// Färbt den Stand grün (an) oder grau (aus) mit Punkt davor.
        var status: Bool?
        let systemImage: String
        let tint: Color
        let target: Target

        var id: String { title }
        var valueColor: Color? { status.map { $0 ? GravityColor.Status.success : GravityColor.textTertiary } }
    }

    private var generalEntries: [MenuEntry] {
        [
            entry("Darstellung", value: unitsSummary, systemImage: "circle.lefthalf.filled", tint: GravityColor.occupancy) {
                PreferencesSection()
            },
            entry("Training", value: weeklyTargetSummary, systemImage: "dumbbell.fill", tint: GravityColor.Data.strength) {
                WorkoutPreferencesSection()
            },
            entry("Erinnerungen", value: remindersSummary, systemImage: "bell.fill", tint: GravityColor.highlight) {
                RemindersSection(reminders: reminders, notifications: notifications)
            },
            entry("Pausen", value: restSummary, systemImage: "timer", tint: GravityColor.strength) {
                RestSettingsSection(session: session)
            },
            entry("GtG", value: gtgSummary, systemImage: "plus.circle.fill", tint: GravityColor.Data.strength) {
                GtGSection()
            },
            entry("Gym-Tasche", value: bagSummary, systemImage: "bag.fill", tint: GravityColor.cardio) {
                GymBagSection()
            },
            entry("Plattenrechner", value: barSummary, systemImage: "circle.circle.fill", tint: GravityColor.body) {
                PlateSettingsSection(session: session)
            },
        ]
    }

    private var connectionEntries: [MenuEntry] {
        [
            entry(
                "Apple Health",
                value: health.isEnabled ? String(localized: "An") : String(localized: "Aus"),
                status: health.isEnabled,
                systemImage: "heart.fill",
                tint: Color(hex: 0xFF375F)
            ) {
                HealthSection(health: health)
            },
            entry(
                music.serviceName,
                value: music.state.isConnected ? String(localized: "Verbunden") : String(localized: "Nicht verbunden"),
                status: music.state.isConnected,
                systemImage: "music.note",
                tint: GravityColor.recovery
            ) {
                MusicSection(music: music)
            },
            entry(
                "Gym",
                value: showsOccupancy ? String(localized: "Auslastung an") : String(localized: "Auslastung aus"),
                status: showsOccupancy,
                systemImage: "building.2.fill",
                tint: GravityColor.cardio
            ) {
                GymSection(checkIn: checkIn)
            },
        ]
    }

    private var dataEntries: [MenuEntry] {
        [
            entry("Datensicherung", value: backupSummary, systemImage: "externaldrive.fill", tint: GravityColor.body) {
                BackupSection(backups: backups, onRestored: onRestored)
            },
            MenuEntry(
                title: String(localized: "Intro erneut abspielen"),
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                target: .action { isShowingIntro = true }
            ),
        ]
    }

    private func entry<Page: View>(
        _ title: String,
        value: String? = nil,
        status: Bool? = nil,
        systemImage: String,
        tint: Color,
        @ViewBuilder content: @escaping () -> Page
    ) -> MenuEntry {
        MenuEntry(
            title: title,
            value: value,
            status: status,
            systemImage: systemImage,
            tint: tint,
            target: .page(AnyView(page(title, content: content)))
        )
    }

    /// Abschnitt als Panel mit Zeilen oder, im Listen-Stil F, als Kacheln.
    @ViewBuilder
    private func menuSection(_ title: String, _ entries: [MenuEntry]) -> some View {
        if listRowStyle == .tiles {
            MenuTileGrid(title) {
                ForEach(entries) { entry in
                    switch entry.target {
                    case .page(let destination):
                        NavigationLink { destination } label: { tile(entry) }
                            .buttonStyle(.plain)
                    case .action(let action):
                        Button(action: action) { tile(entry) }
                            .buttonStyle(.plain)
                    }
                }
            }
        } else {
            GravityPanel(title) {
                ForEach(entries) { entry in
                    switch entry.target {
                    case .page(let destination):
                        PanelLinkRow(
                            title: entry.title,
                            value: entry.value,
                            valueColor: entry.valueColor,
                            systemImage: entry.systemImage,
                            tint: entry.tint
                        ) { destination }
                    case .action(let action):
                        PanelButtonRow(title: entry.title, systemImage: entry.systemImage, tint: entry.tint, action: action)
                    }
                }
            }
        }
    }

    private func tile(_ entry: MenuEntry) -> some View {
        MenuTile(title: entry.title, value: entry.value, valueColor: entry.valueColor, systemImage: entry.systemImage, tint: entry.tint)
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

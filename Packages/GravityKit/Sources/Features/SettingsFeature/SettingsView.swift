import DataTransfer
import DesignSystem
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
    private let onRestored: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingIntro = false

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
        self.onRestored = onRestored
    }

    public var body: some View {
        GravityScreen("Einstellungen") {
            NavigationLink {
                page("Über Gravity") {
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

            GravityPanel("Allgemein") {
                link("Darstellung", systemImage: "circle.lefthalf.filled", tint: GravityColor.occupancy) {
                    PreferencesSection()
                }
                link("Training", systemImage: "dumbbell.fill", tint: GravityColor.Data.strength) {
                    WorkoutPreferencesSection()
                }
                link("Pausen", systemImage: "timer", tint: GravityColor.strength) {
                    RestSettingsSection(session: session)
                }
                link("Gym-Tasche", systemImage: "bag.fill", tint: GravityColor.cardio) {
                    GymBagSection()
                }
                link("Plattenrechner", systemImage: "circle.circle.fill", tint: GravityColor.body) {
                    PlateSettingsSection(session: session)
                }
            }

            GravityPanel("Verbindungen") {
                link("Apple Health", systemImage: "heart.fill", tint: Color(hex: 0xFF375F)) {
                    HealthSection(health: health)
                }
                link(music.serviceName, systemImage: "music.note", tint: GravityColor.recovery) {
                    MusicSection(music: music)
                }
                link("Gym", systemImage: "building.2.fill", tint: GravityColor.cardio) {
                    GymSection(checkIn: checkIn)
                }
            }

            GravityPanel("Daten") {
                link("Datensicherung", systemImage: "externaldrive.fill", tint: GravityColor.body) {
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
    private func link<Page: View>(
        _ title: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder content: @escaping () -> Page
    ) -> some View {
        PanelLinkRow(title: title, systemImage: systemImage, tint: tint) {
            page(title, content: content)
        }
    }

    /// Unterseite: Panels mit kleinem Titel, Symbole wieder getönt statt voll.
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
            onRestored: {}
        )
    }
    .gravityTheme()
}

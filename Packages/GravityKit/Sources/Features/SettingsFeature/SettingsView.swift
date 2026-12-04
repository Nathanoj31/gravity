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
/// Aufbau: Kopf mit Version und Verbindungsstatus, darunter Gruppen auf durchgehenden Flächen
/// (Darstellung, Training, Pausen, Musik, Apple Health, Gym, Datensicherung, Über Gravity).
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
        ScrollView {
            VStack(spacing: GravitySpacing.large) {
                SettingsHeader(
                    info: info,
                    isHealthEnabled: health.isEnabled,
                    isMusicConnected: music.state.track != nil
                )
                PreferencesSection()
                WorkoutPreferencesSection()
                TrainingSettingsSection(session: session)
                MusicSection(music: music)
                HealthSection(health: health)
                GymSection(checkIn: checkIn)
                BackupSection(backups: backups, onRestored: onRestored)
                AboutSection(info: info) { isShowingIntro = true }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(GravityColor.background)
        .navigationTitle("Einstellungen")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fertig") { dismiss() }
            }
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

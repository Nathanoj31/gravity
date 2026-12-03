import DataTransfer
import DesignSystem
import HealthService
import LocationService
import Persistence
import SwiftUI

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
/// Stand: Status von iCloud-Sync, Apple Health (DA-02, DA-03), Gym (SE-04), Datensicherung (DA-08) und Version.
/// Die übrigen Einstellungen folgen in M7.
public struct SettingsView: View {
    private let info: SettingsInfo
    private let backups: any BackupManaging
    private let health: HealthSyncManager
    private let checkIn: any CheckInReminding
    private let onRestored: () -> Void
    @Environment(\.dismiss) private var dismiss

    /// - Parameter onRestored: Wird nach dem Einspielen eines Backups aufgerufen, damit die App
    ///   Navigation und laufendes Training neu lädt.
    public init(
        info: SettingsInfo,
        backups: any BackupManaging,
        health: HealthSyncManager,
        checkIn: any CheckInReminding,
        onRestored: @escaping () -> Void
    ) {
        self.info = info
        self.backups = backups
        self.health = health
        self.checkIn = checkIn
        self.onRestored = onRestored
    }

    public var body: some View {
        List {
            Section("Daten") {
                LabeledContent("iCloud-Sync") {
                    Label(
                        info.isCloudSyncEnabled ? "Aktiv" : "Nur lokal",
                        systemImage: info.isCloudSyncEnabled ? "checkmark.icloud" : "icloud.slash"
                    )
                    .foregroundStyle(info.isCloudSyncEnabled ? GravityColor.recovery : GravityColor.textSecondary)
                }
            }

            HealthSection(health: health)

            GymSection(checkIn: checkIn)

            BackupSection(backups: backups, onRestored: onRestored)

            Section("Über Gravity") {
                LabeledContent("Version", value: info.appVersion)
            }
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle("Einstellungen")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fertig") { dismiss() }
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
            onRestored: {}
        )
    }
    .gravityTheme()
}

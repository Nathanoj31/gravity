import DesignSystem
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
/// Stand M0: Status von iCloud-Sync und Version. Die eigentlichen Einstellungen folgen in M7.
public struct SettingsView: View {
    private let info: SettingsInfo
    @Environment(\.dismiss) private var dismiss

    public init(info: SettingsInfo) {
        self.info = info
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
    NavigationStack {
        SettingsView(info: SettingsInfo(appVersion: "0.1.0 (1)", isCloudSyncEnabled: true))
    }
    .gravityTheme()
}

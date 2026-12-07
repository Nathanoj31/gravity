import DesignSystem
import SwiftUI

/// Karte oben in den Einstellungen: App, Version und auf einen Blick, was verbunden ist.
/// Führt wie bei Bevel als eigene Karte zur Seite „Über Gravity“.
struct SettingsHeader: View {
    let info: SettingsInfo
    let isHealthEnabled: Bool
    /// Name wie im Menüpunkt unter „Verbindungen“, z. B. „Spotify“.
    let musicServiceName: String
    let isMusicConnected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(GravityColor.accent.gradient, in: .rect(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gravity")
                        .font(.headline)
                        .foregroundStyle(GravityColor.textPrimary)
                    Text("Version \(info.appVersion)")
                        .font(.subheadline)
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer(minLength: GravitySpacing.xSmall)
                PanelChevron()
            }
            HStack(spacing: GravitySpacing.xSmall) {
                StatusChip(
                    title: info.isCloudSyncEnabled ? "iCloud" : "Lokal",
                    systemImage: info.isCloudSyncEnabled ? "checkmark.icloud.fill" : "iphone",
                    isActive: info.isCloudSyncEnabled
                )
                StatusChip(title: "Apple Health", systemImage: "heart.fill", isActive: isHealthEnabled)
                StatusChip(title: musicServiceName, systemImage: "music.note", isActive: isMusicConnected)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
        .contentShape(.rect)
    }
}

/// Intro erneut abspielen und Version.
struct AboutSection: View {
    let info: SettingsInfo
    let onReplayIntro: () -> Void

    var body: some View {
        GravityPanel {
            PanelButtonRow(
                title: "Intro erneut abspielen",
                subtitle: "Einheiten, Körpergewicht, Health und Mitteilungen",
                systemImage: "sparkles",
                tint: GravityColor.Data.records,
                action: onReplayIntro
            )
            PanelItem("Version", systemImage: "info.circle.fill", tint: GravityColor.textSecondary) {
                Text(info.appVersion)
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
            PanelItem(
                "Speicherort",
                subtitle: info.isCloudSyncEnabled ? "Mit iCloud synchronisiert" : "Nur auf diesem iPhone, sichern per Backup",
                systemImage: info.isCloudSyncEnabled ? "icloud.fill" : "internaldrive.fill",
                tint: info.isCloudSyncEnabled ? GravityColor.recovery : GravityColor.textSecondary
            )
        }
    }
}

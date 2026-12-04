import DesignSystem
import SwiftUI

/// Kopf der Einstellungen: App, Version und auf einen Blick, was verbunden ist.
/// Ersetzt die frühere Zeile „iCloud-Sync“.
struct SettingsHeader: View {
    let info: SettingsInfo
    let isHealthEnabled: Bool
    let isMusicConnected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(GravityColor.accent.gradient, in: .rect(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gravity")
                        .font(.title2.bold())
                    Text("Version \(info.appVersion)")
                        .font(.subheadline)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            HStack(spacing: GravitySpacing.xSmall) {
                SettingsStatusChip(
                    title: info.isCloudSyncEnabled ? "iCloud" : "Lokal",
                    systemImage: info.isCloudSyncEnabled ? "checkmark.icloud.fill" : "iphone",
                    isActive: info.isCloudSyncEnabled
                )
                SettingsStatusChip(title: "Health", systemImage: "heart.fill", isActive: isHealthEnabled)
                SettingsStatusChip(title: "Spotify", systemImage: "music.note", isActive: isMusicConnected)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .background {
            RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [GravityColor.accent.opacity(0.28), GravityColor.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }
}

/// Intro erneut abspielen und Version.
struct AboutSection: View {
    let info: SettingsInfo
    let onReplayIntro: () -> Void

    var body: some View {
        SettingsGroup("Über Gravity") {
            SettingsButtonRow(
                title: "Intro erneut abspielen",
                subtitle: "Einheiten, Körpergewicht, Health und Mitteilungen",
                systemImage: "sparkles",
                tint: GravityColor.accent,
                action: onReplayIntro
            )
            SettingsRow("Version", systemImage: "info.circle.fill", tint: GravityColor.textSecondary) {
                Text(info.appVersion)
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
            SettingsRow(
                "Speicherort",
                subtitle: info.isCloudSyncEnabled ? "Mit iCloud synchronisiert" : "Nur auf diesem iPhone, sichern per Backup",
                systemImage: info.isCloudSyncEnabled ? "icloud.fill" : "internaldrive.fill",
                tint: info.isCloudSyncEnabled ? GravityColor.recovery : GravityColor.textSecondary
            )
        }
    }
}

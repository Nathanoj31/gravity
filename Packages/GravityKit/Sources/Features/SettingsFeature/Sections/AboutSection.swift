import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Profilkarte oben in den Einstellungen (Variante 10A vom 09.12.2026): Initiale, Name,
/// „Dabei seit · n Trainings“ und der Stand der Verbindungen.
struct SettingsHeader: View {
    let info: SettingsInfo
    let isHealthEnabled: Bool
    let musicServiceName: String
    let isMusicConnected: Bool

    @AppStorage(ProfileSettings.nameKey) private var name = ""
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(spacing: GravitySpacing.small) {
                ProfileAvatar(size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName)
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(summary)
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: GravitySpacing.xSmall)
                PanelChevron()
            }
            HStack(spacing: GravitySpacing.xSmall) {
                StatusChip(title: "Apple Health", systemImage: "heart.fill", isActive: isHealthEnabled)
                StatusChip(title: musicServiceName, systemImage: "music.note", isActive: isMusicConnected)
                StatusChip(
                    title: info.isCloudSyncEnabled ? "iCloud" : "Lokal",
                    systemImage: info.isCloudSyncEnabled ? "checkmark.icloud.fill" : "iphone",
                    isActive: info.isCloudSyncEnabled
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
        .contentShape(.rect)
    }

    private var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Dein Profil") : trimmed
    }

    /// „Dabei seit Dez. 2026 · 42 Trainings“; gezählt wird wie überall nur `countsAsTraining`.
    private var summary: String {
        let counted = workouts.filter(\.countsAsTraining)
        let count = GravityFormat.count(counted.count, String(localized: "Training"), String(localized: "Trainings"))
        guard let first = counted.map(\.startedAt).min() else { return count }
        let since = first.formatted(.dateTime.month(.abbreviated).year().locale(GravityFormat.locale))
        return String(localized: "Dabei seit \(since) · \(count)")
    }
}

/// Profil-Seite hinter der Kopfkarte: Name für Profilkarte und Profil-Knopf, dazu Version und Speicherort.
struct AboutSection: View {
    let info: SettingsInfo
    let onReplayIntro: () -> Void

    @AppStorage(ProfileSettings.nameKey) private var name = ""

    var body: some View {
        GravityPanel("Name", footer: "Der erste Buchstabe erscheint oben rechts als Profil-Knopf.") {
            PanelTextField(String(localized: "Dein Name"), text: $name)
                .textContentType(.givenName)
                .submitLabel(.done)
        }
        GravityPanel("Über Gravity") {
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

import DesignSystem
import MusicService
import SwiftUI

/// Musik außerhalb eines Trainings verbinden und steuern (WO-23): Spotify lässt sich
/// hier schon vor dem Gym anmelden, damit es im Training sofort bereitsteht.
struct MusicSection: View {
    let music: any MusicControlling

    var body: some View {
        SettingsGroup(
            "Musik",
            footer: """
            Gravity steuert die Spotify-App auf diesem iPhone. Spotify muss dafür installiert sein und braucht Premium. \
            Nach dem Abmelden fragt Spotify beim nächsten Verbinden erneut nach der Freigabe.
            """
        ) {
            SettingsRow(music.serviceName, subtitle: statusText, systemImage: "music.note", tint: GravityColor.recovery) {
                switch music.state {
                case .notConnected:
                    Button("Verbinden") { music.connect() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                case .connecting:
                    ProgressView()
                case .playing, .paused:
                    Button("Abmelden") { music.disconnect() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(GravityColor.textSecondary)
                }
            }
            if let track = music.state.track {
                nowPlaying(track)
            }
        }
    }

    private var statusText: String {
        switch music.state {
        case .notConnected: String(localized: "Nicht verbunden")
        case .connecting: String(localized: "Verbinde …")
        case .playing: String(localized: "Verbunden · spielt")
        case .paused: String(localized: "Verbunden · pausiert")
        }
    }

    private func nowPlaying(_ track: MusicTrack) -> some View {
        HStack(spacing: GravitySpacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(track.artist)
                    .font(.caption)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: GravitySpacing.xSmall)
            HStack(spacing: GravitySpacing.large) {
                Button("Zurück", systemImage: "backward.fill") { music.skipToPrevious() }
                Button(
                    music.state.isPlaying ? "Pause" : "Abspielen",
                    systemImage: music.state.isPlaying ? "pause.fill" : "play.fill"
                ) {
                    music.togglePlayPause()
                }
                .font(.title2)
                Button("Weiter", systemImage: "forward.fill") { music.skipToNext() }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(GravityColor.textPrimary)
        }
        .padding(.leading, SettingsMetrics.dividerInset)
        .padding(.trailing, SettingsMetrics.rowHorizontal)
        .padding(.vertical, SettingsMetrics.rowVertical)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: GravitySpacing.large) {
            MusicSection(music: PreviewMusicController())
            MusicSection(music: PreviewMusicController(connected: false))
        }
        .padding()
    }
    .background(GravityColor.background)
    .gravityTheme()
}

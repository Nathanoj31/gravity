import DesignSystem
import MusicService
import SwiftUI

/// Musik außerhalb eines Trainings verbinden und steuern (WO-23): Spotify lässt sich
/// hier schon vor dem Gym anmelden, damit es im Training sofort bereitsteht.
struct MusicSection: View {
    let music: any MusicControlling

    var body: some View {
        GravityPanel(
            footer: """
            Einmal anmelden genügt: Gravity bleibt angemeldet und steuert Spotify, auch wenn es im Hintergrund \
            schläft. Läuft Spotify gar nicht, öffnet „Abspielen“ es kurz. Spotify braucht Premium. \
            „Abmelden“ löscht die Anmeldung in Gravity. Im Training erscheint Spotify erst nach der Anmeldung.

            Anmelden klappt nur mit einem Spotify-Konto, das für Gravity freigeschaltet ist (Spotify erlaubt \
            nur wenige Nutzer je App). Frag dafür, wer dir Gravity gegeben hat.
            """
        ) {
            PanelItem(music.serviceName, subtitle: statusText, systemImage: "music.note", tint: GravityColor.recovery) {
                switch music.state {
                case .notConnected:
                    Button("Verbinden") { music.connect() }
                        .buttonStyle(.gravityFilled)
                        .controlSize(.small)
                case .connecting:
                    ProgressView()
                case .idle, .playing, .paused:
                    Button("Abmelden") { music.disconnect() }
                        .buttonStyle(.gravityOutline)
                        .controlSize(.small)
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
        case .connecting: String(localized: "Verbinde…")
        case .idle: String(localized: "Verbunden · nichts läuft")
        case .playing: String(localized: "Verbunden · spielt")
        case .paused: String(localized: "Verbunden · pausiert")
        }
    }

    private func nowPlaying(_ track: MusicTrack) -> some View {
        HStack(spacing: GravitySpacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .lineLimit(1)
                Text(track.artist)
                    .font(.gravity(.caption))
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
                .font(.gravity(.title2))
                Button("Weiter", systemImage: "forward.fill") { music.skipToNext() }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(GravityColor.textPrimary)
        }
        .padding(.leading, PanelMetrics.iconSize + GravitySpacing.small)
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

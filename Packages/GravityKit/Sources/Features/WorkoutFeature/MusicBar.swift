import DesignSystem
import MusicService
import SwiftUI

/// Musiksteuerung im Live-Workout (WO-23), offen ohne Kasten: Cover, Titel und Interpret, rechts zurück,
/// ein weißer runder Play/Pause-Knopf und weiter.
///
/// Ohne Anmeldung bleibt die Leiste weg: Die Spotify-Client-ID läuft im Entwicklungsmodus und lässt nur eingetragene
/// Nutzer zu. Wer Spotify will, meldet sich unter Einstellungen › Verbindungen an; danach erscheint die Leiste.
struct MusicBar: View {
    let music: any MusicControlling

    var body: some View {
        if music.state != .notConnected {
            bar
        }
    }

    private var bar: some View {
        HStack(spacing: GravitySpacing.small) {
            MusicArtwork(url: music.state.track?.artworkURL)
            switch music.state {
            case .notConnected, .connecting:
                trackText(music.serviceName, music.state == .connecting ? String(localized: "Verbinde…") : String(localized: "Nicht verbunden"))
                Spacer(minLength: 0)
                connectButton
            case .idle:
                trackText(music.serviceName, String(localized: "Bereit · nichts läuft"))
                Spacer(minLength: 0)
                PlayPauseButton(isPlaying: false) { music.togglePlayPause() }
            case .playing(let track), .paused(let track):
                trackText(track.title, track.artist)
                Spacer(minLength: 0)
                controls
            }
        }
        .padding(.vertical, GravitySpacing.xxSmall)
    }

    private func trackText(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
            Text(subtitle)
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
        }
        .lineLimit(1)
    }

    /// Schlichte Kapsel wie die übrigen Knöpfe im Training; kein Glas-Knopf, der auf der Karte hell absteht.
    @ViewBuilder private var connectButton: some View {
        if music.state == .connecting {
            ProgressView()
                .tint(GravityColor.textSecondary)
                .frame(width: 44, height: 36)
        } else {
            Button {
                music.connect()
            } label: {
                Text("Verbinden")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(height: 36)
                    .outlineBackground(.capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
        }
    }

    private var controls: some View {
        HStack(spacing: GravitySpacing.small) {
            Button("Zurück", systemImage: "backward.fill") { music.skipToPrevious() }
                .frame(width: 36, height: 44)
            PlayPauseButton(isPlaying: music.state.isPlaying) { music.togglePlayPause() }
            Button("Weiter", systemImage: "forward.fill") { music.skipToNext() }
                .frame(width: 36, height: 44)
        }
        .labelStyle(.iconOnly)
        .font(.gravity(.title3))
        .buttonStyle(.plain)
        .foregroundStyle(GravityColor.textPrimary)
    }
}

/// Musik in der kleinen Kopfleiste beim Scrollen (Mischung B, 14.12.2026): Cover, Titel und Interpret,
/// Play/Pause und Weiter. Ohne Verbindung bleibt der Platz leer, damit die Leiste ruhig bleibt.
struct CompactMusicControls: View {
    let music: any MusicControlling

    var body: some View {
        switch music.state {
        case .notConnected, .connecting:
            EmptyView()
        case .idle:
            PlayPauseButton(isPlaying: false, size: 32) { music.togglePlayPause() }
        case .playing(let track), .paused(let track):
            HStack(spacing: GravitySpacing.xSmall) {
                MusicArtwork(url: track.artworkURL, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(track.title)
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(track.artist)
                        .font(.gravity(.caption2))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                .lineLimit(1)
                .frame(maxWidth: 120, alignment: .leading)
                PlayPauseButton(isPlaying: music.state.isPlaying, size: 32) { music.togglePlayPause() }
                Button("Weiter", systemImage: "forward.fill") { music.skipToNext() }
                    .labelStyle(.iconOnly)
                    .font(.gravity(.body))
                    .foregroundStyle(GravityColor.textPrimary)
                    .frame(width: 32, height: 40)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
        }
    }
}

/// Weißer runder Knopf für Abspielen/Pause, der einzige gefüllte Knopf der Musikzeile.
private struct PlayPauseButton: View {
    let isPlaying: Bool
    var size: CGFloat = 40
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.gravity(.body, weight: .bold))
                .foregroundStyle(GravityColor.background)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .background(GravityColor.textPrimary, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? Text("Pause") : Text("Abspielen"))
    }
}

/// Cover des laufenden Titels; ohne Cover eine ruhige Fläche mit Notensymbol.
private struct MusicArtwork: View {
    let url: URL?
    var size: CGFloat = 44

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.gravity(.title3))
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(GravityColor.surfaceElevated)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.23, style: .continuous))
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack {
        MusicBar(music: PreviewMusicController())
        MusicBar(music: PreviewMusicController(connected: false))
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

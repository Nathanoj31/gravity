import DesignSystem
import MusicService
import SwiftUI

/// Musiksteuerung im Live-Workout (WO-23): Titel, Play/Pause, vor und zurück.
struct MusicBar: View {
    let music: any MusicControlling

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Image(systemName: "music.note")
                .font(.title3)
                .foregroundStyle(GravityColor.recovery)
                .frame(width: 32)
            switch music.state {
            case .notConnected, .connecting:
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.serviceName).font(.subheadline.weight(.semibold))
                    Text(music.state == .connecting ? "Verbinde…" : "Nicht verbunden")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer()
                connectButton
            case .idle:
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.serviceName).font(.subheadline.weight(.semibold))
                    Text("Bereit · nichts läuft")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer()
                Button("Abspielen", systemImage: "play.fill") { music.togglePlayPause() }
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .buttonStyle(.plain)
                    .foregroundStyle(GravityColor.textPrimary)
            case .playing(let track), .paused(let track):
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(track.artist).font(.caption).foregroundStyle(GravityColor.textSecondary).lineLimit(1)
                }
                Spacer()
                controls
            }
        }
        .padding(GravitySpacing.small)
        .panelSurface()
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
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(height: 36)
                    .background(GravityColor.surfaceElevated, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
        }
    }

    private var controls: some View {
        HStack(spacing: GravitySpacing.medium) {
            Button("Zurück", systemImage: "backward.fill") { music.skipToPrevious() }
            Button(music.state.isPlaying ? "Pause" : "Abspielen", systemImage: music.state.isPlaying ? "pause.fill" : "play.fill") {
                music.togglePlayPause()
            }
            .font(.title3)
            Button("Weiter", systemImage: "forward.fill") { music.skipToNext() }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .foregroundStyle(GravityColor.textPrimary)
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

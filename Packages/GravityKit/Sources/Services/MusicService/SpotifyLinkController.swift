import Foundation
import Observation
import UIKit

/// Erste Stufe der Spotify-Anbindung: öffnet die Spotify-App.
///
/// Titel anzeigen und steuern braucht das Spotify iOS SDK mit einer eigenen Client-ID
/// (developer.spotify.com). Bis dahin bleibt der Zustand „nicht verbunden“.
@MainActor
@Observable
public final class SpotifyLinkController: MusicControlling {
    public private(set) var state: MusicPlaybackState = .notConnected
    public let serviceName = "Spotify"

    public init() {}

    public func connect() {
        guard let url = URL(string: "spotify:") else { return }
        UIApplication.shared.open(url)
    }

    public func togglePlayPause() {}
    public func skipToNext() {}
    public func skipToPrevious() {}
}

/// Attrappe für Previews und Tests.
@MainActor
@Observable
public final class PreviewMusicController: MusicControlling {
    public private(set) var state: MusicPlaybackState
    public let serviceName = "Spotify"
    private let tracks = [
        MusicTrack(title: "Lose Yourself", artist: "Eminem"),
        MusicTrack(title: "Till I Collapse", artist: "Eminem"),
        MusicTrack(title: "Eye of the Tiger", artist: "Survivor"),
    ]
    private var index = 0

    public init(connected: Bool = true) {
        state = connected ? .playing(tracks[0]) : .notConnected
    }

    public func connect() {
        state = .playing(tracks[index])
    }

    public func disconnect() {
        state = .notConnected
    }

    public func togglePlayPause() {
        guard let track = state.track else { return }
        state = state.isPlaying ? .paused(track) : .playing(track)
    }

    public func skipToNext() {
        index = (index + 1) % tracks.count
        state = .playing(tracks[index])
    }

    public func skipToPrevious() {
        index = (index + tracks.count - 1) % tracks.count
        state = .playing(tracks[index])
    }
}

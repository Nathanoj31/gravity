import Foundation
import Observation

/// Ein Titel, wie ihn die Musik-App meldet.
public struct MusicTrack: Equatable, Sendable {
    public var title: String
    public var artist: String
    /// Cover des Albums bzw. Podcasts, falls die Musik-App eines liefert.
    public var artworkURL: URL?

    public init(title: String, artist: String, artworkURL: URL? = nil) {
        self.title = title
        self.artist = artist
        self.artworkURL = artworkURL
    }
}

public enum MusicPlaybackState: Equatable, Sendable {
    /// Keine Verbindung: Der Musik-Bereich zeigt „nicht verbunden“ (architecture.md, Abschnitt 5).
    case notConnected
    case connecting
    /// Angemeldet, aber gerade läuft nichts (Spotify pausiert ohne Titel oder auf keinem Gerät aktiv).
    case idle
    case playing(MusicTrack)
    case paused(MusicTrack)

    public var track: MusicTrack? {
        switch self {
        case .playing(let track), .paused(let track): track
        case .notConnected, .connecting, .idle: nil
        }
    }

    /// Angemeldet bzw. mit der Musik-App verbunden, auch wenn gerade nichts läuft.
    public var isConnected: Bool {
        switch self {
        case .idle, .playing, .paused: true
        case .notConnected, .connecting: false
        }
    }

    public var isPlaying: Bool {
        if case .playing = self { return true }
        return false
    }
}

/// Musiksteuerung im Training (WO-23). Die Oberfläche kennt nur dieses Protokoll;
/// die Spotify-Anbindung lässt sich austauschen, ohne das WorkoutFeature anzufassen.
@MainActor
public protocol MusicControlling: AnyObject, Observable {
    var state: MusicPlaybackState { get }
    /// Name der Musik-App für die Oberfläche.
    var serviceName: String { get }
    /// Meldet sich an bzw. öffnet die Musik-App.
    func connect()
    /// Trennt die Verbindung und vergisst die Anmeldung. Beim nächsten „Verbinden“ fragt die Musik-App neu.
    func disconnect()
    func togglePlayPause()
    func skipToNext()
    func skipToPrevious()
    /// Rückkehr aus der Musik-App nach der Anmeldung. `true`, wenn die URL zur Musik-App gehörte.
    func handleOpenURL(_ url: URL) -> Bool
    /// Gravity kommt in den Vordergrund: Wiedergabe wieder beobachten.
    func appDidBecomeActive()
    /// Gravity geht in den Hintergrund: Beobachten pausieren.
    func appWillResignActive()
}

public extension MusicControlling {
    func disconnect() {}
    func handleOpenURL(_ url: URL) -> Bool { false }
    func appDidBecomeActive() {}
    func appWillResignActive() {}
}

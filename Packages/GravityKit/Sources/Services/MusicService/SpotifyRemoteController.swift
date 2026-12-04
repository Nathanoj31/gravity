import Foundation
import Observation
@preconcurrency import SpotifyiOS

/// Spotify-Steuerung über das Spotify iOS SDK („App Remote“, WO-23).
///
/// Ablauf: Beim ersten „Verbinden“ öffnet sich Spotify zur Freigabe und springt über
/// `gravity://spotify-login-callback` zurück. Mit dem erhaltenen Token verbindet sich Gravity
/// mit der laufenden Spotify-App, liest den aktuellen Titel und steuert die Wiedergabe.
/// Spotify verlangt, die Verbindung im Hintergrund zu trennen; im Vordergrund wird sie still
/// wieder aufgebaut.
///
/// Rückrufe des SDK kommen über `nonisolated`-Methoden herein und werden auf den MainActor gelegt.
@MainActor
@Observable
public final class SpotifyRemoteController: NSObject, MusicControlling {
    public private(set) var state: MusicPlaybackState = .notConnected
    public let serviceName = "Spotify"

    private let appRemote: SPTAppRemote
    private let redirectURL: URL
    private let defaults: UserDefaults
    /// Ob der laufende Verbindungsversuch vom Nutzer kam. Nur dann wird bei einem Fehler neu angemeldet.
    @ObservationIgnored private var isUserInitiated = false

    static let tokenKey = "music.spotify.accessToken"

    public init(clientID: String, redirectURL: URL, defaults: UserDefaults = .standard) {
        let configuration = SPTConfiguration(clientID: clientID, redirectURL: redirectURL)
        appRemote = SPTAppRemote(configuration: configuration, logLevel: .error)
        self.redirectURL = redirectURL
        self.defaults = defaults
        super.init()
        appRemote.connectionParameters.accessToken = defaults.string(forKey: Self.tokenKey)
        appRemote.delegate = self
    }

    // MARK: - MusicControlling

    public func connect() {
        guard !appRemote.isConnected else { return }
        isUserInitiated = true
        state = .connecting
        if appRemote.connectionParameters.accessToken == nil {
            authorize()
        } else {
            appRemote.connect()
        }
    }

    public func disconnect() {
        isUserInitiated = false
        defaults.removeObject(forKey: Self.tokenKey)
        appRemote.connectionParameters.accessToken = nil
        if appRemote.isConnected {
            appRemote.disconnect()
        }
        state = .notConnected
    }

    public func togglePlayPause() {
        guard let track = state.track, let player = appRemote.playerAPI else { return }
        if state.isPlaying {
            player.pause(nil)
            state = .paused(track)
        } else {
            player.resume(nil)
            state = .playing(track)
        }
    }

    public func skipToNext() {
        appRemote.playerAPI?.skip(toNext: nil)
    }

    public func skipToPrevious() {
        appRemote.playerAPI?.skip(toPrevious: nil)
    }

    public func handleOpenURL(_ url: URL) -> Bool {
        // Gravity nutzt dasselbe Schema für eigene Links; nur der Spotify-Rückweg ist gemeint.
        guard url.scheme == redirectURL.scheme, url.host() == redirectURL.host(),
              let parameters = appRemote.authorizationParameters(from: url)
        else { return false }
        if let token = parameters[SPTAppRemoteAccessTokenKey] {
            defaults.set(token, forKey: Self.tokenKey)
            appRemote.connectionParameters.accessToken = token
            state = .connecting
            appRemote.connect()
        } else {
            isUserInitiated = false
            state = .notConnected
        }
        return true
    }

    public func appDidBecomeActive() {
        guard !appRemote.isConnected, appRemote.connectionParameters.accessToken != nil, state != .connecting else { return }
        appRemote.connect()
    }

    public func appWillResignActive() {
        guard appRemote.isConnected else { return }
        appRemote.disconnect()
    }

    // MARK: - Ablauf

    /// Öffnet Spotify zur Freigabe; Spotify spielt dabei den zuletzt gehörten Titel weiter.
    private func authorize() {
        isUserInitiated = false
        appRemote.authorizeAndPlayURI("", completionHandler: Self.authorizationHandler { @Sendable [weak self] isAvailable in
            guard !isAvailable else { return }
            Task { @MainActor in self?.state = .notConnected }
        })
    }

    private func didConnect() {
        isUserInitiated = false
        guard let player = appRemote.playerAPI else { return }
        player.delegate = self
        player.subscribe(toPlayerState: Self.stateCallback { [weak self] newState in
            guard let newState else { return }
            Task { @MainActor in self?.state = newState }
        })
    }

    private func didFailToConnect() {
        if isUserInitiated {
            // Gespeichertes Token ist abgelaufen oder Spotify läuft nicht: neu anmelden weckt Spotify auf.
            defaults.removeObject(forKey: Self.tokenKey)
            appRemote.connectionParameters.accessToken = nil
            authorize()
        } else {
            state = .notConnected
        }
    }

    // MARK: - Übersetzung (ohne Actor, weil das SDK sie von beliebigen Threads ruft)

    nonisolated static func playbackState(from playerState: any SPTAppRemotePlayerState) -> MusicPlaybackState {
        let track = MusicTrack(title: playerState.track.name, artist: playerState.track.artist.name)
        return playerState.isPaused ? .paused(track) : .playing(track)
    }

    nonisolated private static func stateCallback(
        _ handler: @escaping @Sendable (MusicPlaybackState?) -> Void
    ) -> SPTAppRemoteCallback {
        { result, _ in
            handler((result as? any SPTAppRemotePlayerState).map(playbackState(from:)))
        }
    }

    nonisolated private static func authorizationHandler(
        _ handler: @escaping @Sendable (Bool) -> Void
    ) -> (Bool) -> Void {
        { isAvailable in handler(isAvailable) }
    }
}

// MARK: - SDK-Delegates

extension SpotifyRemoteController: SPTAppRemoteDelegate, SPTAppRemotePlayerStateDelegate {
    nonisolated public func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        Task { @MainActor in self.didConnect() }
    }

    nonisolated public func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: (any Error)?) {
        Task { @MainActor in self.didFailToConnect() }
    }

    nonisolated public func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: (any Error)?) {
        Task { @MainActor in self.state = .notConnected }
    }

    nonisolated public func playerStateDidChange(_ playerState: any SPTAppRemotePlayerState) {
        let newState = Self.playbackState(from: playerState)
        Task { @MainActor in self.state = newState }
    }
}

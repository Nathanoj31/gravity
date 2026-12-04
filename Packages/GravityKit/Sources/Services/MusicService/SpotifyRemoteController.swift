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
/// Stabilität: Direkt nach der Rückkehr aus Spotify oder dem Wechsel in den Vordergrund ist
/// Spotify oft noch nicht bereit. Darum versucht Gravity es mehrmals mit kurzer Pause, bevor
/// „nicht verbunden“ erscheint. Das Token gilt laut Spotify eine Stunde; danach führt
/// „Verbinden“ ohne Umweg direkt zur Freigabe in Spotify.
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
    /// Weitere Versuche, bevor ein Verbindungsfehler zählt.
    @ObservationIgnored private var remainingRetries = 0
    /// Geplanter (verzögerter) Verbindungsversuch.
    @ObservationIgnored private var pendingAttempt: Task<Void, Never>?
    /// Spotify ist zur Freigabe geöffnet; die Antwort kommt über `handleOpenURL`.
    @ObservationIgnored private var isAwaitingAuthorization = false

    static let tokenKey = "music.spotify.accessToken"
    static let tokenExpiryKey = "music.spotify.accessTokenExpiry"
    /// Spotify-Tokens gelten 60 Minuten; etwas Puffer, damit kein Versuch mit fast abgelaufenem Token startet.
    static let tokenLifetime: TimeInterval = 55 * 60
    /// Pause zwischen zwei Versuchen.
    static let retryDelay: Duration = .milliseconds(1_200)

    public init(clientID: String, redirectURL: URL, defaults: UserDefaults = .standard) {
        let configuration = SPTConfiguration(clientID: clientID, redirectURL: redirectURL)
        appRemote = SPTAppRemote(configuration: configuration, logLevel: .error)
        self.redirectURL = redirectURL
        self.defaults = defaults
        super.init()
        appRemote.connectionParameters.accessToken = hasValidStoredToken ? defaults.string(forKey: Self.tokenKey) : nil
        appRemote.delegate = self
    }

    // MARK: - MusicControlling

    public func connect() {
        guard !appRemote.isConnected else { return }
        isUserInitiated = true
        state = .connecting
        if hasValidStoredToken, appRemote.connectionParameters.accessToken != nil {
            attemptConnection(retries: 1)
        } else {
            authorize()
        }
    }

    public func disconnect() {
        isUserInitiated = false
        cancelPendingAttempt()
        forgetToken()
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
        isAwaitingAuthorization = false
        if let token = parameters[SPTAppRemoteAccessTokenKey] {
            defaults.set(token, forKey: Self.tokenKey)
            defaults.set(Date.now.addingTimeInterval(Self.tokenLifetime), forKey: Self.tokenExpiryKey)
            appRemote.connectionParameters.accessToken = token
            isUserInitiated = false
            state = .connecting
            // Spotify braucht nach dem Zurückspringen einen Moment, bis es Verbindungen annimmt.
            attemptConnection(retries: 3, after: .milliseconds(500))
        } else {
            isUserInitiated = false
            state = .notConnected
        }
        return true
    }

    public func appDidBecomeActive() {
        if isAwaitingAuthorization {
            // Ohne Freigabe zurückgekommen (z. B. über „◀ Spotify“): nicht ewig „Verbinde …“ zeigen.
            pendingAttempt = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, let self, self.isAwaitingAuthorization else { return }
                self.pendingAttempt = nil
                self.isAwaitingAuthorization = false
                self.state = .notConnected
            }
            return
        }
        guard !appRemote.isConnected, pendingAttempt == nil, state != .connecting else { return }
        guard hasValidStoredToken else {
            forgetToken()
            state = .notConnected
            return
        }
        state = .connecting
        attemptConnection(retries: 2, after: .milliseconds(300))
    }

    public func appWillResignActive() {
        cancelPendingAttempt()
        guard appRemote.isConnected else { return }
        appRemote.disconnect()
    }

    // MARK: - Ablauf

    /// Öffnet Spotify zur Freigabe; Spotify spielt dabei den zuletzt gehörten Titel weiter.
    private func authorize() {
        isUserInitiated = false
        isAwaitingAuthorization = true
        appRemote.authorizeAndPlayURI("", completionHandler: Self.authorizationHandler { @Sendable [weak self] isAvailable in
            guard !isAvailable else { return }
            Task { @MainActor in self?.state = .notConnected }
        })
    }

    private var hasValidStoredToken: Bool {
        guard defaults.string(forKey: Self.tokenKey) != nil,
              let expiry = defaults.object(forKey: Self.tokenExpiryKey) as? Date
        else { return false }
        return expiry > .now
    }

    private func forgetToken() {
        defaults.removeObject(forKey: Self.tokenKey)
        defaults.removeObject(forKey: Self.tokenExpiryKey)
        appRemote.connectionParameters.accessToken = nil
    }

    /// Verbindet nach `delay`; schlägt es fehl, folgen bis zu `retries` weitere Versuche.
    private func attemptConnection(retries: Int, after delay: Duration = .zero) {
        cancelPendingAttempt()
        remainingRetries = retries
        scheduleAttempt(after: delay)
    }

    private func scheduleAttempt(after delay: Duration) {
        pendingAttempt = Task { [weak self] in
            if delay > .zero {
                try? await Task.sleep(for: delay)
            }
            guard !Task.isCancelled, let self else { return }
            self.pendingAttempt = nil
            self.appRemote.connect()
        }
    }

    private func cancelPendingAttempt() {
        pendingAttempt?.cancel()
        pendingAttempt = nil
        remainingRetries = 0
    }

    private func didConnect() {
        isUserInitiated = false
        remainingRetries = 0
        guard let player = appRemote.playerAPI else { return }
        player.delegate = self
        player.subscribe(toPlayerState: Self.stateCallback { [weak self] newState in
            guard let newState else { return }
            Task { @MainActor in self?.state = newState }
        })
    }

    private func didFailToConnect() {
        if remainingRetries > 0 {
            remainingRetries -= 1
            scheduleAttempt(after: Self.retryDelay)
            return
        }
        if isUserInitiated {
            // Spotify läuft nicht oder das Token gilt nicht mehr: die Freigabe weckt Spotify auf.
            forgetToken()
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

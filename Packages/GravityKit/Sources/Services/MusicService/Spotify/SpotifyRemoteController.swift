import Foundation
import Observation
@preconcurrency import SpotifyiOS

/// Spotify-Steuerung über das Spotify iOS SDK („App Remote“, WO-23).
///
/// Anmeldung: einmalig per PKCE im System-Browserfenster (`SpotifyWebLogin`). Gravity bekommt
/// dabei ein Refresh-Token, legt es im Schlüsselbund ab und holt sich damit selbst neue
/// Access-Tokens. Die Anmeldung bleibt so bestehen, bis Spotify sie zurückzieht oder du dich
/// abmeldest – auch über App-Neustarts und Updates hinweg.
///
/// Verbindung: App Remote spricht mit der laufenden Spotify-App. Spotify verlangt, die Verbindung
/// im Hintergrund zu trennen; im Vordergrund baut Gravity sie still wieder auf (mit frischem Token
/// und mehreren Versuchen). Läuft Spotify gar nicht, kann Gravity es nur aufwecken, indem es
/// Spotify kurz öffnet – das passiert nur nach einem Tipp auf „Verbinden“.
///
/// Rückrufe des SDK kommen über `nonisolated`-Methoden herein und werden auf den MainActor gelegt.
@MainActor
@Observable
public final class SpotifyRemoteController: NSObject, MusicControlling {
    public private(set) var state: MusicPlaybackState = .notConnected
    public let serviceName = "Spotify"

    private let appRemote: SPTAppRemote
    private let redirectURL: URL
    private let auth: SpotifyAuthClient
    private let tokenStore: any SpotifyTokenStoring
    private let webLogin = SpotifyWebLogin()
    @ObservationIgnored private var tokens: SpotifyTokens?
    /// Ob der laufende Verbindungsversuch vom Nutzer kam. Nur dann darf Gravity Spotify öffnen.
    @ObservationIgnored private var isUserInitiated = false
    /// Weitere Versuche, bevor ein Verbindungsfehler zählt.
    @ObservationIgnored private var remainingRetries = 0
    /// Geplanter (verzögerter) Verbindungsversuch oder Zeitlimit.
    @ObservationIgnored private var pendingAttempt: Task<Void, Never>?
    /// Anmeldefenster ist offen.
    @ObservationIgnored private var isLoggingIn = false
    /// Spotify ist zum Aufwecken geöffnet; die Antwort kommt über `handleOpenURL`.
    @ObservationIgnored private var isWakingSpotify = false

    /// Pause zwischen zwei Verbindungsversuchen.
    static let retryDelay: Duration = .milliseconds(1_200)
    /// Access-Tokens aus dem Aufwecken über die Spotify-App gelten eine Stunde.
    static let wakeTokenLifetime: TimeInterval = 55 * 60
    /// Frühere Ablage des Access-Tokens (vor der dauerhaften Anmeldung); wird beim Start entfernt.
    static let legacyTokenKeys = ["music.spotify.accessToken", "music.spotify.accessTokenExpiry"]

    public init(
        clientID: String,
        redirectURL: URL,
        tokenStore: any SpotifyTokenStoring = KeychainSpotifyTokenStore(),
        defaults: UserDefaults = .standard
    ) {
        let configuration = SPTConfiguration(clientID: clientID, redirectURL: redirectURL)
        appRemote = SPTAppRemote(configuration: configuration, logLevel: .error)
        self.redirectURL = redirectURL
        self.tokenStore = tokenStore
        auth = SpotifyAuthClient(clientID: clientID, redirectURL: redirectURL)
        super.init()
        tokens = tokenStore.load()
        appRemote.connectionParameters.accessToken = tokens?.accessToken
        appRemote.delegate = self
        Self.legacyTokenKeys.forEach(defaults.removeObject(forKey:))
    }

    // MARK: - MusicControlling

    public func connect() {
        guard !appRemote.isConnected, !isLoggingIn else { return }
        isUserInitiated = true
        state = .connecting
        Task { await connectWithFreshToken(retries: 1) }
    }

    public func disconnect() {
        isUserInitiated = false
        cancelPendingAttempt()
        tokenStore.delete()
        tokens = nil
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

    /// Rückweg nach dem Aufwecken über die Spotify-App. Die Anmeldung selbst läuft über das
    /// Browserfenster und kommt hier nicht an.
    public func handleOpenURL(_ url: URL) -> Bool {
        // Gravity nutzt dasselbe Schema für eigene Links; nur der Spotify-Rückweg ist gemeint.
        guard url.scheme == redirectURL.scheme, url.host() == redirectURL.host(),
              let parameters = appRemote.authorizationParameters(from: url)
        else { return false }
        isWakingSpotify = false
        isUserInitiated = false
        if let accessToken = parameters[SPTAppRemoteAccessTokenKey] {
            if var current = tokens {
                current.accessToken = accessToken
                current.expiresAt = Date.now.addingTimeInterval(Self.wakeTokenLifetime)
                store(current)
            } else {
                appRemote.connectionParameters.accessToken = accessToken
            }
            state = .connecting
            // Spotify braucht nach dem Zurückspringen einen Moment, bis es Verbindungen annimmt.
            attemptConnection(retries: 3, after: .milliseconds(500))
        } else {
            state = .notConnected
        }
        return true
    }

    public func appDidBecomeActive() {
        if isWakingSpotify {
            // Ohne Antwort aus Spotify zurückgekommen (z. B. über „◀ Spotify“): nicht ewig „Verbinde …“ zeigen.
            pendingAttempt = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, let self, self.isWakingSpotify else { return }
                self.pendingAttempt = nil
                self.isWakingSpotify = false
                self.state = .notConnected
            }
            return
        }
        guard tokens != nil, !appRemote.isConnected, !isLoggingIn, pendingAttempt == nil, state != .connecting else { return }
        state = .connecting
        Task { await connectWithFreshToken(retries: 2, after: .milliseconds(300)) }
    }

    public func appWillResignActive() {
        guard !isLoggingIn else { return }
        cancelPendingAttempt()
        guard appRemote.isConnected else { return }
        appRemote.disconnect()
    }

    // MARK: - Anmeldung und Tokens

    /// Erneuert das Access-Token bei Bedarf und verbindet dann. Ohne Anmeldung startet sie,
    /// sofern der Nutzer „Verbinden“ getippt hat.
    private func connectWithFreshToken(retries: Int, after delay: Duration = .zero) async {
        guard let current = tokens else {
            if isUserInitiated {
                await logIn()
            } else {
                state = .notConnected
            }
            return
        }
        if current.needsRefresh() {
            do {
                let renewed = try await auth.refresh(current.refreshToken)
                store(renewed)
            } catch SpotifyAuthError.revoked {
                forgetTokens()
                if isUserInitiated {
                    await logIn()
                } else {
                    state = .notConnected
                }
                return
            } catch {
                // Kein Netz o. Ä.: Das alte Token ist ohnehin abgelaufen, also später erneut.
                isUserInitiated = false
                state = .notConnected
                return
            }
        }
        attemptConnection(retries: retries, after: delay)
    }

    private func logIn() async {
        isLoggingIn = true
        defer { isLoggingIn = false }
        let pkce = PKCEPair.make()
        let loginState = UUID().uuidString
        do {
            guard let url = auth.authorizationURL(challenge: pkce.challenge, state: loginState) else {
                throw SpotifyAuthError.invalidResponse
            }
            let callback = try await webLogin.authorize(url: url, callbackScheme: redirectURL.scheme ?? "gravity")
            let code = try SpotifyAuthClient.code(from: callback, expectedState: loginState)
            let newTokens = try await auth.exchange(code: code, verifier: pkce.verifier)
            store(newTokens)
            attemptConnection(retries: 3)
        } catch {
            isUserInitiated = false
            state = .notConnected
        }
    }

    private func store(_ newTokens: SpotifyTokens) {
        tokens = newTokens
        tokenStore.save(newTokens)
        appRemote.connectionParameters.accessToken = newTokens.accessToken
    }

    private func forgetTokens() {
        tokens = nil
        tokenStore.delete()
        appRemote.connectionParameters.accessToken = nil
    }

    // MARK: - Verbindung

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

    /// Spotify läuft nicht (oder schläft): kurz öffnen und zurückspringen lassen.
    /// Spielt dabei den zuletzt gehörten Titel weiter.
    private func wakeSpotify() {
        isUserInitiated = false
        isWakingSpotify = true
        appRemote.authorizeAndPlayURI("", completionHandler: Self.authorizationHandler { @Sendable [weak self] isAvailable in
            guard !isAvailable else { return }
            Task { @MainActor in
                self?.isWakingSpotify = false
                self?.state = .notConnected
            }
        })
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
            wakeSpotify()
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

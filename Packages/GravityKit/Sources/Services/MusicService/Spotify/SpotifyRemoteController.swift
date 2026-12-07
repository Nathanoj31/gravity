import Foundation
import Observation
@preconcurrency import SpotifyiOS

/// Spotify-Steuerung für Gravity (WO-23).
///
/// **Anmeldung:** einmalig per PKCE im System-Browserfenster (`SpotifyWebLogin`). Das Refresh-Token
/// liegt im Schlüsselbund; `SpotifyTokenProvider` holt damit selbst neue Access-Tokens. Gravity bleibt
/// angemeldet, bis du dich abmeldest oder Spotify die Anmeldung zurückzieht (spätestens nach 6 Monaten).
///
/// **Steuerung:** über die Spotify Web API (`SpotifyWebPlayer`), nicht über eine Live-Verbindung zur
/// Spotify-App. Die frühere App-Remote-Verbindung riss ab, sobald Spotify im Hintergrund schlief
/// (Spotify trennt sie nach ~30 s Pause), und ließ sich nur durch Öffnen von Spotify wieder aufbauen.
/// Die Web API funktioniert unabhängig davon, solange Spotify auf einem Gerät aktiv ist.
///
/// **Aufwecken:** Ist gar kein Spotify-Gerät aktiv, holt „Abspielen“ die Wiedergabe aufs iPhone; ist
/// auch das iPhone nicht erreichbar, öffnet Gravity Spotify kurz (SDK `authorizeAndPlayURI`), Spotify
/// spielt weiter und springt von selbst zurück.
@MainActor
@Observable
public final class SpotifyRemoteController: MusicControlling {
    public private(set) var state: MusicPlaybackState = .notConnected
    public let serviceName = "Spotify"

    private let appRemote: SPTAppRemote
    private let redirectURL: URL
    private let auth: SpotifyAuthClient
    private let tokens: SpotifyTokenProvider
    private let player: SpotifyWebPlayer
    private let webLogin = SpotifyWebLogin()
    @ObservationIgnored private var isLoggedIn = false
    @ObservationIgnored private var isAppActive = true
    @ObservationIgnored private var isLoggingIn = false
    @ObservationIgnored private var polling: Task<Void, Never>?
    /// Bis wann nach einem Tipp keine Abfrage den Zustand überschreibt (Spotify meldet Änderungen verzögert).
    @ObservationIgnored private var optimisticUntil = Date.distantPast

    /// Abfrageabstand, während Musik läuft (Titelwechsel zeigen).
    static let playingPollInterval: Duration = .seconds(5)
    /// Abfrageabstand, wenn nichts läuft.
    static let idlePollInterval: Duration = .seconds(20)
    /// So lange zeigt die Oberfläche nach einem Tipp das erwartete Ergebnis.
    static let optimisticWindow: TimeInterval = 2
    /// Frühere Ablage des Access-Tokens (vor der dauerhaften Anmeldung); wird beim Start entfernt.
    static let legacyTokenKeys = ["music.spotify.accessToken", "music.spotify.accessTokenExpiry"]

    public init(
        clientID: String,
        redirectURL: URL,
        tokenStore: any SpotifyTokenStoring = KeychainSpotifyTokenStore(),
        player: SpotifyWebPlayer = SpotifyWebPlayer(),
        defaults: UserDefaults = .standard
    ) {
        let configuration = SPTConfiguration(clientID: clientID, redirectURL: redirectURL)
        appRemote = SPTAppRemote(configuration: configuration, logLevel: .error)
        self.redirectURL = redirectURL
        self.player = player
        let auth = SpotifyAuthClient(clientID: clientID, redirectURL: redirectURL)
        self.auth = auth
        tokens = SpotifyTokenProvider(store: tokenStore) { refreshToken in
            try await auth.refresh(refreshToken)
        }
        isLoggedIn = tokenStore.load() != nil
        state = isLoggedIn ? .idle : .notConnected
        Self.legacyTokenKeys.forEach(defaults.removeObject(forKey:))
        startPolling()
    }

    // MARK: - MusicControlling

    /// Ohne Anmeldung: anmelden. Mit Anmeldung: Zustand sofort neu holen.
    public func connect() {
        guard !isLoggingIn else { return }
        if isLoggedIn {
            Task { await refreshPlayback() }
        } else {
            Task { await logIn() }
        }
    }

    /// Abmelden: Gravity vergisst die Anmeldung, „Verbinden“ fragt danach wieder.
    public func disconnect() {
        stopPolling()
        isLoggedIn = false
        state = .notConnected
        Task { await tokens.clear() }
    }

    public func togglePlayPause() {
        if state.isPlaying {
            if let track = state.track { show(.paused(track)) }
            run(.pause)
        } else {
            if let track = state.track { show(.playing(track)) }
            Task { await resume() }
        }
    }

    public func skipToNext() {
        run(.next)
    }

    public func skipToPrevious() {
        run(.previous)
    }

    /// Rückweg aus Spotify nach dem Aufwecken. Die Anmeldung selbst läuft über das Browserfenster
    /// und kommt hier nicht an.
    public func handleOpenURL(_ url: URL) -> Bool {
        // Gravity nutzt dasselbe Schema für eigene Links; nur der Spotify-Rückweg ist gemeint.
        guard url.scheme == redirectURL.scheme, url.host() == redirectURL.host() else { return false }
        // Spotify braucht nach dem Zurückspringen einen Moment, bis die Web API das Gerät meldet.
        Task {
            try? await Task.sleep(for: .seconds(1))
            await refreshPlayback()
        }
        return true
    }

    public func appDidBecomeActive() {
        isAppActive = true
        startPolling()
    }

    public func appWillResignActive() {
        isAppActive = false
        stopPolling()
    }

    // MARK: - Anmeldung

    private func logIn() async {
        isLoggingIn = true
        state = .connecting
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
            await tokens.save(newTokens)
            isLoggedIn = true
            state = .idle
            startPolling()
        } catch {
            state = .notConnected
        }
    }

    /// Spotify hat die Anmeldung zurückgezogen: „Verbinden“ zeigen.
    private func loginExpired() {
        stopPolling()
        isLoggedIn = false
        state = .notConnected
    }

    // MARK: - Zustand abfragen

    private func startPolling() {
        guard isLoggedIn, isAppActive, polling == nil else { return }
        polling = Task { [weak self] in
            while !Task.isCancelled {
                guard let delay = await self?.pollOnce() else { return }
                try? await Task.sleep(for: delay)
            }
        }
    }

    private func stopPolling() {
        polling?.cancel()
        polling = nil
    }

    /// Eine Abfrage; liefert die Pause bis zur nächsten.
    private func pollOnce() async -> Duration {
        do {
            try await fetchPlayback()
        } catch SpotifyPlayerError.rateLimited(let retryAfter) {
            return .seconds(max(retryAfter, 5))
        } catch {
            // Kein Netz o. Ä.: letzten Stand stehen lassen und später erneut fragen.
        }
        return state.isPlaying ? Self.playingPollInterval : Self.idlePollInterval
    }

    private func refreshPlayback() async {
        try? await fetchPlayback()
    }

    private func fetchPlayback() async throws {
        guard isLoggedIn else { return }
        let playback = try await authorized { [player] token in try await player.playback(accessToken: token) }
        guard Date.now >= optimisticUntil else { return }
        state = playback?.musicState ?? .idle
    }

    // MARK: - Steuern

    private func run(_ command: SpotifyWebPlayer.Command) {
        Task {
            try? await authorized { [player] token in try await player.send(command, accessToken: token) }
            await refreshSoon()
        }
    }

    /// Weiterspielen. Ist kein Gerät aktiv, auf dem iPhone fortsetzen oder Spotify wecken.
    private func resume() async {
        do {
            try await authorized { [player] token in try await player.send(.play, accessToken: token) }
        } catch SpotifyPlayerError.noActiveDevice {
            await resumeOnThisPhone()
        } catch {
            // Kein Netz o. Ä.: Die nächste Abfrage zeigt den echten Zustand.
        }
        await refreshSoon()
    }

    private func resumeOnThisPhone() async {
        let devices = (try? await authorized { [player] token in try await player.devices(accessToken: token) }) ?? []
        if let phone = devices.first(where: { $0.type == "Smartphone" }) {
            do {
                try await authorized { [player] token in try await player.transfer(to: phone.id, accessToken: token) }
                return
            } catch {
                // iPhone nicht erreichbar: Spotify wecken.
            }
        }
        wakeSpotify()
    }

    /// Spotify läuft nicht: kurz öffnen; es spielt den letzten Titel weiter und springt zurück.
    private func wakeSpotify() {
        optimisticUntil = .distantPast
        appRemote.authorizeAndPlayURI("", completionHandler: Self.authorizationHandler { _ in })
    }

    private func show(_ expected: MusicPlaybackState) {
        state = expected
        optimisticUntil = Date.now.addingTimeInterval(Self.optimisticWindow)
    }

    private func refreshSoon() async {
        try? await Task.sleep(for: .milliseconds(700))
        optimisticUntil = .distantPast
        await refreshPlayback()
    }

    /// Führt eine Anfrage mit gültigem Token aus. Lehnt Spotify das Token ab, einmal mit neuem versuchen.
    private func authorized<T: Sendable>(_ request: @Sendable (String) async throws -> T) async throws -> T {
        do {
            do {
                let token = try await tokens.accessToken()
                return try await request(token)
            } catch SpotifyPlayerError.unauthorized {
                let token = try await tokens.accessToken(forceRefresh: true)
                return try await request(token)
            }
        } catch SpotifyAuthError.revoked {
            loginExpired()
            throw SpotifyAuthError.revoked
        }
    }

    nonisolated private static func authorizationHandler(
        _ handler: @escaping @Sendable (Bool) -> Void
    ) -> (Bool) -> Void {
        { isAvailable in handler(isAvailable) }
    }
}

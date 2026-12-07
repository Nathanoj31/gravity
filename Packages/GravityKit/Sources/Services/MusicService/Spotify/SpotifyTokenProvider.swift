import Foundation

/// Verwaltet die Spotify-Anmeldung: liefert ein gültiges Access-Token und erneuert es bei Bedarf.
///
/// Spotify tauscht beim Erneuern das Refresh-Token aus; das alte gilt danach nicht mehr. Laufen zwei
/// Erneuerungen gleichzeitig, bekommt die zweite `invalid_grant` – und die Anmeldung wäre verloren.
/// Darum läuft hier immer höchstens eine Erneuerung, alle anderen Anfragen warten auf deren Ergebnis.
public actor SpotifyTokenProvider {
    public typealias Refresh = @Sendable (_ refreshToken: String) async throws -> SpotifyTokens

    private let store: any SpotifyTokenStoring
    private let refresh: Refresh
    private var tokens: SpotifyTokens?
    private var runningRefresh: Task<SpotifyTokens, any Error>?

    public init(store: any SpotifyTokenStoring, refresh: @escaping Refresh) {
        self.store = store
        self.refresh = refresh
        tokens = store.load()
    }

    /// Ob eine Anmeldung gespeichert ist.
    public var isLoggedIn: Bool { tokens != nil }

    /// Gültiges Access-Token. `forceRefresh` erneuert auch ein scheinbar gültiges Token
    /// (z. B. wenn Spotify es mit 401 abgelehnt hat).
    /// - Throws: `SpotifyAuthError.revoked`, wenn Spotify die Anmeldung zurückgezogen hat
    ///   (z. B. nach 6 Monaten); die gespeicherte Anmeldung ist dann gelöscht.
    public func accessToken(forceRefresh: Bool = false, now: Date = .now) async throws -> String {
        guard let current = tokens else { throw SpotifyAuthError.revoked }
        if !forceRefresh, !current.needsRefresh(now: now) {
            return current.accessToken
        }
        return try await renewed(from: current).accessToken
    }

    /// Neue Anmeldung übernehmen.
    public func save(_ newTokens: SpotifyTokens) {
        runningRefresh?.cancel()
        runningRefresh = nil
        tokens = newTokens
        store.save(newTokens)
    }

    /// Abmelden: Anmeldung vergessen.
    public func clear() {
        runningRefresh?.cancel()
        runningRefresh = nil
        tokens = nil
        store.delete()
    }

    private func renewed(from current: SpotifyTokens) async throws -> SpotifyTokens {
        if let runningRefresh {
            return try await runningRefresh.value
        }
        let task = Task { [refresh] in try await refresh(current.refreshToken) }
        runningRefresh = task
        defer {
            if runningRefresh == task { runningRefresh = nil }
        }
        do {
            let renewed = try await task.value
            // Inzwischen abgemeldet oder neu angemeldet: das Ergebnis nicht mehr speichern.
            if tokens?.refreshToken == current.refreshToken {
                tokens = renewed
                store.save(renewed)
            }
            return renewed
        } catch SpotifyAuthError.revoked {
            if tokens?.refreshToken == current.refreshToken {
                tokens = nil
                store.delete()
            }
            throw SpotifyAuthError.revoked
        }
    }
}

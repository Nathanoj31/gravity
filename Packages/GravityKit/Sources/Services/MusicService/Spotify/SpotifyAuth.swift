import CryptoKit
import Foundation
import Security

/// Zugangsdaten für Spotify: kurzlebiges Access-Token (1 Stunde) und Refresh-Token,
/// mit dem Gravity sich ohne erneute Anmeldung ein neues Access-Token holt.
public struct SpotifyTokens: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date

    public init(accessToken: String, refreshToken: String, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    /// Kurz vor Ablauf schon erneuern, damit kein Verbindungsversuch mit einem sterbenden Token startet.
    public func needsRefresh(now: Date = .now) -> Bool {
        expiresAt <= now.addingTimeInterval(120)
    }
}

public enum SpotifyAuthError: Error, Equatable {
    /// Spotify hat die Anmeldung zurückgezogen (Refresh-Token ungültig): neu anmelden.
    case revoked
    case invalidResponse
    case missingCode
    case stateMismatch
    case denied
}

/// PKCE-Paar für die Anmeldung ohne Client-Secret (RFC 7636).
public struct PKCEPair: Sendable {
    public let verifier: String
    public let challenge: String

    public static func make() -> PKCEPair {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            bytes = (0..<32).map { _ in UInt8.random(in: .min ... .max) }
        }
        let verifier = base64URL(Data(bytes))
        return PKCEPair(verifier: verifier, challenge: challenge(for: verifier))
    }

    public static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Spricht mit dem Spotify-Konto-Server: Anmelde-URL bauen, Code gegen Tokens tauschen, Tokens erneuern.
/// Authorization Code mit PKCE: kein Client-Secret in der App, kein eigener Server nötig.
public struct SpotifyAuthClient: Sendable {
    public let clientID: String
    public let redirectURL: URL
    private let session: URLSession

    /// `app-remote-control` braucht die Steuerung der Spotify-App, die übrigen das Lesen und Steuern der Wiedergabe.
    static let scopes = [
        "app-remote-control",
        "user-read-playback-state",
        "user-modify-playback-state",
        "user-read-currently-playing",
    ]
    static let authorizeEndpoint = URL(string: "https://accounts.spotify.com/authorize")
    static let tokenEndpoint = URL(string: "https://accounts.spotify.com/api/token")

    public init(clientID: String, redirectURL: URL, session: URLSession = .shared) {
        self.clientID = clientID
        self.redirectURL = redirectURL
        self.session = session
    }

    public func authorizationURL(challenge: String, state: String) -> URL? {
        guard let endpoint = Self.authorizeEndpoint,
              var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        else { return nil }
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: redirectURL.absoluteString),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "scope", value: Self.scopes.joined(separator: " ")),
        ]
        return components.url
    }

    /// Liest den Code aus der Rücksprung-URL `gravity://spotify-login-callback?code=…&state=…`.
    public static func code(from callbackURL: URL, expectedState: String) throws -> String {
        let items = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if value("error") != nil { throw SpotifyAuthError.denied }
        guard value("state") == expectedState else { throw SpotifyAuthError.stateMismatch }
        guard let code = value("code"), !code.isEmpty else { throw SpotifyAuthError.missingCode }
        return code
    }

    public func exchange(code: String, verifier: String) async throws -> SpotifyTokens {
        try await requestTokens([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURL.absoluteString,
            "client_id": clientID,
            "code_verifier": verifier,
        ], previousRefreshToken: nil)
    }

    public func refresh(_ refreshToken: String) async throws -> SpotifyTokens {
        try await requestTokens([
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": clientID,
        ], previousRefreshToken: refreshToken)
    }

    private func requestTokens(_ form: [String: String], previousRefreshToken: String?) async throws -> SpotifyTokens {
        guard let endpoint = Self.tokenEndpoint else { throw SpotifyAuthError.invalidResponse }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Self.formEncoded(form).utf8)
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return try Self.decodeTokens(data, status: status, previousRefreshToken: previousRefreshToken)
    }

    /// Wertet die Antwort des Token-Endpunkts aus. Spotify schickt beim Erneuern nicht immer ein
    /// neues Refresh-Token; dann bleibt das bisherige gültig.
    static func decodeTokens(_ data: Data, status: Int, previousRefreshToken: String?, now: Date = .now) throws -> SpotifyTokens {
        struct Body: Decodable {
            let accessToken: String?
            let refreshToken: String?
            let expiresIn: Double?
            let error: String?

            enum CodingKeys: String, CodingKey {
                case accessToken = "access_token"
                case refreshToken = "refresh_token"
                case expiresIn = "expires_in"
                case error
            }
        }
        let body = try? JSONDecoder().decode(Body.self, from: data)
        if body?.error == "invalid_grant" {
            throw SpotifyAuthError.revoked
        }
        guard (200..<300).contains(status), let body, let accessToken = body.accessToken,
              let refreshToken = body.refreshToken ?? previousRefreshToken
        else { throw SpotifyAuthError.invalidResponse }
        return SpotifyTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAt: now.addingTimeInterval(body.expiresIn ?? 3_600)
        )
    }

    static func formEncoded(_ form: [String: String]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return form
            .sorted { $0.key < $1.key }
            .map { key, value in
                let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(key)=\(encoded)"
            }
            .joined(separator: "&")
    }
}

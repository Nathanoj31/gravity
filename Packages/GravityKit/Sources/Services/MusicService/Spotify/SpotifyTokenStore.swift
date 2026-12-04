import Foundation
import Security

/// Ablage der Spotify-Zugangsdaten. Im Schlüsselbund, damit die Anmeldung App-Updates übersteht
/// und nicht im Klartext in den Einstellungen liegt.
public protocol SpotifyTokenStoring: Sendable {
    func load() -> SpotifyTokens?
    func save(_ tokens: SpotifyTokens)
    func delete()
}

public struct KeychainSpotifyTokenStore: SpotifyTokenStoring {
    private let service: String
    private let account = "spotify-tokens"

    public init(service: String = "com.nathanoj31.gravity.spotify") {
        self.service = service
    }

    public func load() -> SpotifyTokens? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return try? JSONDecoder().decode(SpotifyTokens.self, from: data)
    }

    public func save(_ tokens: SpotifyTokens) {
        guard let data = try? JSONEncoder().encode(tokens) else { return }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            // Auch bei gesperrtem iPhone lesbar, damit die Musik im Training nach dem Entsperren sofort wieder geht.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = baseQuery.merging(attributes) { _, new in new }
            SecItemAdd(item as CFDictionary, nil)
        }
    }

    public func delete() {
        SecItemDelete(baseQuery as CFDictionary)
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}

/// Ablage nur im Speicher, für Tests und Previews.
public final class InMemorySpotifyTokenStore: SpotifyTokenStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var tokens: SpotifyTokens?

    public init(tokens: SpotifyTokens? = nil) {
        self.tokens = tokens
    }

    public func load() -> SpotifyTokens? {
        lock.withLock { tokens }
    }

    public func save(_ tokens: SpotifyTokens) {
        lock.withLock { self.tokens = tokens }
    }

    public func delete() {
        lock.withLock { tokens = nil }
    }
}

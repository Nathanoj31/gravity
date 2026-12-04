import Foundation
@testable import MusicService
import Testing

struct PKCETests {
    @Test func challengeIsBase64URLOfSHA256() {
        // Vergleichswert mit Python berechnet: base64url(sha256(verifier)) ohne „=“.
        let challenge = PKCEPair.challenge(for: "dBjftJeZ4CVP-mJ92K9qXh0Gc0cQ1Oh2Y2-ZMVnKmY0")
        #expect(challenge == "CO6_cQ7qWKjStKRz5Tdos6l4J7T6T7qZVGpyQbmfx9U")
    }

    @Test func generatedVerifierIsValid() {
        let pair = PKCEPair.make()
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        #expect((43...128).contains(pair.verifier.count))
        #expect(pair.verifier.unicodeScalars.allSatisfy { allowed.contains($0) })
        #expect(pair.challenge == PKCEPair.challenge(for: pair.verifier))
        #expect(PKCEPair.make().verifier != pair.verifier)
    }
}

struct SpotifyAuthClientTests {
    private let redirect = URL(string: "gravity://spotify-login-callback")
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func authorizationURLCarriesPKCEAndScopes() throws {
        let client = SpotifyAuthClient(clientID: "abc", redirectURL: try #require(redirect))
        let url = try #require(client.authorizationURL(challenge: "xyz", state: "s1"))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        #expect(url.host() == "accounts.spotify.com")
        #expect(value("response_type") == "code")
        #expect(value("code_challenge_method") == "S256")
        #expect(value("code_challenge") == "xyz")
        #expect(value("redirect_uri") == "gravity://spotify-login-callback")
        #expect(value("scope")?.contains("app-remote-control") == true)
    }

    @Test func codeIsReadFromCallback() throws {
        let url = try #require(URL(string: "gravity://spotify-login-callback?code=CODE&state=s1"))
        #expect(try SpotifyAuthClient.code(from: url, expectedState: "s1") == "CODE")
        #expect(throws: SpotifyAuthError.stateMismatch) {
            try SpotifyAuthClient.code(from: url, expectedState: "other")
        }
        let denied = try #require(URL(string: "gravity://spotify-login-callback?error=access_denied&state=s1"))
        #expect(throws: SpotifyAuthError.denied) {
            try SpotifyAuthClient.code(from: denied, expectedState: "s1")
        }
    }

    @Test func tokensAreDecoded() throws {
        let json = Data(#"{"access_token":"A","token_type":"Bearer","expires_in":3600,"refresh_token":"R"}"#.utf8)
        let tokens = try SpotifyAuthClient.decodeTokens(json, status: 200, previousRefreshToken: nil, now: now)
        #expect(tokens == SpotifyTokens(accessToken: "A", refreshToken: "R", expiresAt: now.addingTimeInterval(3_600)))
    }

    @Test func refreshKeepsPreviousRefreshTokenWhenNoneIsSent() throws {
        let json = Data(#"{"access_token":"B","expires_in":3600}"#.utf8)
        let tokens = try SpotifyAuthClient.decodeTokens(json, status: 200, previousRefreshToken: "R", now: now)
        #expect(tokens.refreshToken == "R")
        #expect(tokens.accessToken == "B")
    }

    @Test func invalidGrantMeansRevoked() {
        let json = Data(#"{"error":"invalid_grant","error_description":"Refresh token revoked"}"#.utf8)
        #expect(throws: SpotifyAuthError.revoked) {
            try SpotifyAuthClient.decodeTokens(json, status: 400, previousRefreshToken: "R", now: now)
        }
    }

    @Test func formIsPercentEncoded() {
        let body = SpotifyAuthClient.formEncoded(["redirect_uri": "gravity://cb", "a": "x y"])
        #expect(body == "a=x%20y&redirect_uri=gravity%3A%2F%2Fcb")
    }

    @Test func refreshIsDueShortlyBeforeExpiry() {
        let tokens = SpotifyTokens(accessToken: "A", refreshToken: "R", expiresAt: now.addingTimeInterval(60))
        #expect(tokens.needsRefresh(now: now))
        #expect(!tokens.needsRefresh(now: now.addingTimeInterval(-600)))
    }
}

struct SpotifyTokenStoreTests {
    @Test func inMemoryStoreRoundTrips() {
        let store = InMemorySpotifyTokenStore()
        let tokens = SpotifyTokens(accessToken: "A", refreshToken: "R", expiresAt: .distantFuture)
        store.save(tokens)
        #expect(store.load() == tokens)
        store.delete()
        #expect(store.load() == nil)
    }
}

import Foundation
@testable import MusicService
import Testing

struct SpotifyWebPlayerTests {
    @Test func songIsDecoded() throws {
        let json = Data(#"""
        {"is_playing":true,"item":{"name":"Till I Collapse","artists":[{"name":"Eminem"},{"name":"Nate Dogg"}]}}
        """#.utf8)
        let playback = try SpotifyWebPlayer.decodePlayback(json, status: 200)
        #expect(playback == SpotifyPlayback(track: MusicTrack(title: "Till I Collapse", artist: "Eminem, Nate Dogg"), isPlaying: true))
        #expect(playback?.musicState == .playing(MusicTrack(title: "Till I Collapse", artist: "Eminem, Nate Dogg")))
    }

    @Test func podcastEpisodeUsesShowName() throws {
        let json = Data(#"{"is_playing":false,"item":{"name":"Folge 12","show":{"name":"Gym Talk"}}}"#.utf8)
        let playback = try SpotifyWebPlayer.decodePlayback(json, status: 200)
        #expect(playback?.musicState == .paused(MusicTrack(title: "Folge 12", artist: "Gym Talk")))
    }

    @Test func smallestUsableCoverIsPicked() throws {
        let json = Data(#"""
        {"is_playing":true,"item":{"name":"Wide Awake","artists":[{"name":"Katy Perry"}],"album":{"name":"Prism","images":[
        {"url":"https://i.scdn.co/640","width":640},{"url":"https://i.scdn.co/300","width":300},{"url":"https://i.scdn.co/64","width":64}]}}}
        """#.utf8)
        let track = try SpotifyWebPlayer.decodePlayback(json, status: 200)?.track
        #expect(track?.artworkURL == URL(string: "https://i.scdn.co/64"))
    }

    @Test func nothingActiveMeansIdle() throws {
        #expect(try SpotifyWebPlayer.decodePlayback(Data(), status: 204) == nil)
        let json = Data(#"{"is_playing":true,"item":null}"#.utf8)
        #expect(try SpotifyWebPlayer.decodePlayback(json, status: 200)?.musicState == .idle)
    }

    @Test func devicesAreDecoded() throws {
        let json = Data(#"""
        {"devices":[{"id":"P1","name":"iPhone","type":"Smartphone","is_active":false},{"id":null,"name":"Gesperrt","type":"Speaker"}]}
        """#.utf8)
        let devices = try SpotifyWebPlayer.decodeDevices(json)
        #expect(devices == [SpotifyDevice(id: "P1", name: "iPhone", type: "Smartphone", isActive: false)])
    }

    @Test func statusCodesMapToErrors() throws {
        try SpotifyWebPlayer.check(status: 204)
        #expect(throws: SpotifyPlayerError.unauthorized) { try SpotifyWebPlayer.check(status: 401) }
        #expect(throws: SpotifyPlayerError.noActiveDevice) { try SpotifyWebPlayer.check(status: 404) }
        #expect(throws: SpotifyPlayerError.rateLimited(retryAfter: 7)) {
            try SpotifyWebPlayer.check(status: 429, retryAfter: "7")
        }
        #expect(throws: SpotifyPlayerError.forbidden) { try SpotifyWebPlayer.check(status: 403) }
        // Pause, obwohl schon pausiert: kein Fehler.
        let restriction = Data(#"{"error":{"status":403,"message":"Player command failed: Restriction violated","reason":"UNKNOWN"}}"#.utf8)
        try SpotifyWebPlayer.check(status: 403, data: restriction)
    }

    @Test func requestsCarryTokenAndMethod() {
        let request = SpotifyWebPlayer.request(path: "next", method: "POST", accessToken: "A")
        #expect(request.url?.absoluteString == "https://api.spotify.com/v1/me/player/next")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer A")
        let state = SpotifyWebPlayer.request(path: "", method: "GET", accessToken: "A")
        #expect(state.url?.absoluteString == "https://api.spotify.com/v1/me/player")
    }
}

struct SpotifyTokenProviderTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    /// Zählt Erneuerungen und gibt jedes Mal ein neues Refresh-Token aus, wie Spotify.
    private actor RefreshCounter {
        var calls = 0

        func refresh(_ token: String, now: Date) async throws -> SpotifyTokens {
            calls += 1
            try await Task.sleep(for: .milliseconds(50))
            return SpotifyTokens(accessToken: "A\(calls)", refreshToken: "R\(calls)", expiresAt: now.addingTimeInterval(3_600))
        }
    }

    @Test func validTokenIsReturnedWithoutRefresh() async throws {
        let valid = SpotifyTokens(accessToken: "A", refreshToken: "R", expiresAt: now.addingTimeInterval(600))
        let store = InMemorySpotifyTokenStore(tokens: valid)
        let provider = SpotifyTokenProvider(store: store) { _ in throw SpotifyAuthError.invalidResponse }
        #expect(try await provider.accessToken(now: now) == "A")
    }

    @Test func concurrentRequestsShareOneRefresh() async throws {
        let store = InMemorySpotifyTokenStore(tokens: SpotifyTokens(accessToken: "A", refreshToken: "R0", expiresAt: now))
        let counter = RefreshCounter()
        let refreshedAt = now
        let provider = SpotifyTokenProvider(store: store) { token in try await counter.refresh(token, now: refreshedAt) }
        async let first = provider.accessToken(now: now)
        async let second = provider.accessToken(now: now)
        let tokens = try await [first, second]
        #expect(tokens == ["A1", "A1"])
        #expect(await counter.calls == 1)
        #expect(store.load()?.refreshToken == "R1")
    }

    @Test func revokedLoginIsForgotten() async {
        let store = InMemorySpotifyTokenStore(tokens: SpotifyTokens(accessToken: "A", refreshToken: "R", expiresAt: now))
        let provider = SpotifyTokenProvider(store: store) { _ in throw SpotifyAuthError.revoked }
        await #expect(throws: SpotifyAuthError.revoked) { try await provider.accessToken(now: now) }
        #expect(store.load() == nil)
        #expect(await provider.isLoggedIn == false)
    }
}

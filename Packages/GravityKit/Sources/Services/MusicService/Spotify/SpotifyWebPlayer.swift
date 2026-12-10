import Foundation

/// Was gerade in Spotify läuft, laut Web API.
public struct SpotifyPlayback: Equatable, Sendable {
    public var track: MusicTrack?
    public var isPlaying: Bool

    public init(track: MusicTrack?, isPlaying: Bool) {
        self.track = track
        self.isPlaying = isPlaying
    }

    /// Zustand für die Oberfläche. Ohne Titel (nichts geladen, Werbung) gilt Spotify als bereit.
    public var musicState: MusicPlaybackState {
        guard let track else { return .idle }
        return isPlaying ? .playing(track) : .paused(track)
    }
}

/// Ein Spotify-Gerät (iPhone, Mac, Lautsprecher …), auf dem Musik laufen kann.
public struct SpotifyDevice: Equatable, Sendable {
    public var id: String
    public var name: String
    public var type: String
    public var isActive: Bool

    public init(id: String, name: String, type: String, isActive: Bool) {
        self.id = id
        self.name = name
        self.type = type
        self.isActive = isActive
    }
}

public enum SpotifyPlayerError: Error, Equatable {
    /// Access-Token abgelaufen oder ungültig: erneuern und noch einmal versuchen.
    case unauthorized
    /// Kein Spotify-Gerät aktiv: Spotify auf dem iPhone muss erst geweckt werden.
    case noActiveDevice
    /// Zu viele Anfragen; erst nach dieser Wartezeit erneut fragen.
    case rateLimited(retryAfter: TimeInterval)
    /// Spotify lehnt ab (z. B. kein Premium).
    case forbidden
    case unexpectedStatus(Int)
}

/// Steuert Spotify über die Web API (`/me/player`).
///
/// Anders als App Remote braucht das keine laufende Verbindung zur Spotify-App: Solange Spotify auf
/// irgendeinem Gerät aktiv ist, lassen sich Titel lesen und steuern – auch wenn Spotify im Hintergrund
/// schläft. Nur wenn gar kein Gerät aktiv ist, muss Spotify einmal geweckt werden.
public struct SpotifyWebPlayer: Sendable {
    public enum Command: Sendable {
        case play, pause, next, previous
    }

    static let baseURL = URL(string: "https://api.spotify.com/v1/me/player")
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// Aktuelle Wiedergabe; `nil`, wenn auf keinem Gerät etwas geladen ist.
    public func playback(accessToken: String) async throws -> SpotifyPlayback? {
        let response = try await send(Self.request(path: "", method: "GET", accessToken: accessToken))
        try Self.check(status: response.status, retryAfter: response.retryAfter, data: response.data)
        return try Self.decodePlayback(response.data, status: response.status)
    }

    public func send(_ command: Command, accessToken: String) async throws {
        let request = switch command {
        case .play: Self.request(path: "play", method: "PUT", accessToken: accessToken)
        case .pause: Self.request(path: "pause", method: "PUT", accessToken: accessToken)
        case .next: Self.request(path: "next", method: "POST", accessToken: accessToken)
        case .previous: Self.request(path: "previous", method: "POST", accessToken: accessToken)
        }
        let response = try await send(request)
        try Self.check(status: response.status, retryAfter: response.retryAfter, data: response.data)
    }

    public func devices(accessToken: String) async throws -> [SpotifyDevice] {
        let response = try await send(Self.request(path: "devices", method: "GET", accessToken: accessToken))
        try Self.check(status: response.status, retryAfter: response.retryAfter, data: response.data)
        return try Self.decodeDevices(response.data)
    }

    /// Wiedergabe auf `deviceID` holen und dort weiterspielen.
    public func transfer(to deviceID: String, accessToken: String) async throws {
        var request = Self.request(path: "", method: "PUT", accessToken: accessToken)
        request.setValue(nil, forHTTPHeaderField: "Content-Length")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["device_ids": [deviceID], "play": true])
        let response = try await send(request)
        try Self.check(status: response.status, retryAfter: response.retryAfter, data: response.data)
    }

    // MARK: - Anfrage und Antwort (statisch, damit testbar)

    static func request(path: String, method: String, accessToken: String) -> URLRequest {
        let url = baseURL.map { path.isEmpty ? $0 : $0.appending(path: path) } ?? URL(filePath: "/")
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 10
        if method != "GET" {
            // Spotify verlangt bei PUT/POST ohne Inhalt eine Länge von 0.
            request.setValue("0", forHTTPHeaderField: "Content-Length")
        }
        return request
    }

    static func check(status: Int, retryAfter: String? = nil, data: Data = Data()) throws {
        switch status {
        case 200..<300:
            return
        case 401:
            throw SpotifyPlayerError.unauthorized
        case 404:
            throw SpotifyPlayerError.noActiveDevice
        case 429:
            throw SpotifyPlayerError.rateLimited(retryAfter: retryAfter.flatMap(TimeInterval.init) ?? 30)
        case 403:
            // „Restriction violated“ (z. B. Pause, obwohl schon pausiert) ist kein echter Fehler.
            if String(bytes: data, encoding: .utf8)?.localizedCaseInsensitiveContains("restriction") == true { return }
            throw SpotifyPlayerError.forbidden
        default:
            throw SpotifyPlayerError.unexpectedStatus(status)
        }
    }

    static func decodePlayback(_ data: Data, status: Int) throws -> SpotifyPlayback? {
        // 204: Spotify ist auf keinem Gerät aktiv.
        guard status != 204, !data.isEmpty else { return nil }
        let body = try JSONDecoder().decode(PlaybackBody.self, from: data)
        let track = body.item.map { item in
            MusicTrack(
                title: item.name,
                artist: item.artists?.map(\.name).joined(separator: ", ") ?? item.show?.name ?? "",
                artworkURL: Self.artwork(in: item.album?.images ?? item.images ?? item.show?.images ?? [])
            )
        }
        return SpotifyPlayback(track: track, isPlaying: body.isPlaying ?? false)
    }

    /// Kleinstes Cover ab 64 px; Spotify liefert meist 640, 300 und 64 px.
    static func artwork(in images: [PlaybackBody.Image]) -> URL? {
        let usable = images.filter { ($0.width ?? 0) >= 64 }.min { ($0.width ?? 0) < ($1.width ?? 0) }
        return (usable ?? images.first).flatMap { URL(string: $0.url) }
    }

    static func decodeDevices(_ data: Data) throws -> [SpotifyDevice] {
        try JSONDecoder().decode(DevicesBody.self, from: data).devices.compactMap { device in
            guard let id = device.id else { return nil }
            return SpotifyDevice(id: id, name: device.name, type: device.type, isActive: device.isActive ?? false)
        }
    }

    private struct Response {
        let data: Data
        let status: Int
        /// „Retry-After“, nur bei 429 gesetzt.
        let retryAfter: String?
    }

    private func send(_ request: URLRequest) async throws -> Response {
        let (data, response) = try await session.data(for: request)
        let http = response as? HTTPURLResponse
        return Response(data: data, status: http?.statusCode ?? 0, retryAfter: http?.value(forHTTPHeaderField: "Retry-After"))
    }
}

// MARK: - JSON

struct PlaybackBody: Decodable {
    struct Image: Decodable {
        let url: String
        let width: Int?
    }

    struct Named: Decodable {
        let name: String
        let images: [Image]?
    }

    /// Song (`artists`, Cover am `album`) oder Podcast-Folge (`show`, Cover an der Folge).
    struct Item: Decodable {
        let name: String
        let artists: [Named]?
        let album: Named?
        let show: Named?
        let images: [Image]?
    }

    let isPlaying: Bool?
    let item: Item?

    enum CodingKeys: String, CodingKey {
        case isPlaying = "is_playing"
        case item
    }
}

private struct DevicesBody: Decodable {
    struct Device: Decodable {
        let id: String?
        let name: String
        let type: String
        let isActive: Bool?

        enum CodingKeys: String, CodingKey {
            case id, name, type
            case isActive = "is_active"
        }
    }

    let devices: [Device]
}

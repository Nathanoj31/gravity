import Foundation

/// Lädt die Auslastung von der Fitness-First-Website (SY-05, requirements.md Abschnitt 7).
///
/// Abrufe passieren nur auf Anfrage und werden fünf Minuten zwischengespeichert.
public actor FitnessFirstOccupancyService: GymOccupancyProviding {
    public typealias Loader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private let clubID: @Sendable () -> String
    private let loader: Loader
    private let parser = OccupancyParser()
    private let cacheDuration: TimeInterval
    private let now: @Sendable () -> Date
    private var cache: (clubID: String, value: GymWeekOccupancy)?

    /// - Parameter clubID: Wird bei jedem Abruf gelesen, damit eine Änderung in den Einstellungen sofort gilt.
    public init(
        clubID: @escaping @Sendable () -> String = { FitnessFirstOccupancyService.storedClubID },
        cacheDuration: TimeInterval = 5 * 60,
        now: @escaping @Sendable () -> Date = { .now },
        loader: @escaping Loader = { try await URLSession.shared.data(for: $0) }
    ) {
        self.clubID = clubID
        self.cacheDuration = cacheDuration
        self.now = now
        self.loader = loader
    }

    /// Club-ID aus den Einstellungen, sonst Ettlingen.
    public static var storedClubID: String {
        let stored = UserDefaults.standard.string(forKey: GymSettings.clubIDKey)?.trimmingCharacters(in: .whitespaces) ?? ""
        return stored.isEmpty ? GymSettings.defaultClubID : stored
    }

    public static func url(clubID: String) -> URL? {
        URL(string: "https://www.fitnessfirst.de/club/api/usage/week/\(clubID)")
    }

    public func weekOccupancy(forceRefresh: Bool) async throws -> GymWeekOccupancy {
        let id = clubID()
        let date = now()
        if !forceRefresh, let cache, cache.clubID == id, date.timeIntervalSince(cache.value.fetchedAt) < cacheDuration {
            return cache.value
        }
        guard let url = Self.url(clubID: id) else { throw GymOccupancyError.unavailable }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        do {
            let (body, response) = try await loader(request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw GymOccupancyError.unavailable
            }
            data = body
        } catch let error as GymOccupancyError {
            throw error
        } catch {
            throw GymOccupancyError.unavailable
        }
        let value = try parser.parse(data, fetchedAt: date)
        cache = (id, value)
        return value
    }
}

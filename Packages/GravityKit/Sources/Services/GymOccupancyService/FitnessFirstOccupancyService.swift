import Foundation

/// Lädt die Auslastung von der Fitness-First-Website (SY-05, requirements.md Abschnitt 7).
///
/// Abrufe passieren nur auf Anfrage und werden 15 Minuten zwischengespeichert. Mit `store` teilen sich App,
/// Widgets und Watch den Stand, und nach einer Sperre der Website ruht jeder Abruf zwölf Stunden
/// (`FitnessFirstStore`). Auch „Neu laden“ fragt höchstens einmal pro Minute ab.
public actor FitnessFirstOccupancyService: GymOccupancyProviding {
    public typealias Loader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private let clubID: @Sendable () -> String
    private let loader: Loader
    private let parser = OccupancyParser()
    private let cacheDuration: TimeInterval
    private let now: @Sendable () -> Date
    private let store: FitnessFirstStore?
    private var cache: (clubID: String, value: GymWeekOccupancy)?
    /// Pause nach einer Sperre, wenn es keinen gemeinsamen Speicher gibt.
    private var pausedUntil: Date?

    static let cacheKey = "gym.occupancy.cache"
    /// Kürzester Abstand zweier Abrufe, auch beim Herunterziehen.
    static let minimumInterval: TimeInterval = 60

    /// Letzte gute Antwort im gemeinsamen Speicher; die Rohdaten werden beim Lesen neu ausgewertet.
    private struct StoredResponse: Codable {
        var clubID: String
        var fetchedAt: Date
        var body: Data
    }

    /// - Parameters:
    ///   - clubID: Wird bei jedem Abruf gelesen, damit eine Änderung in den Einstellungen sofort gilt.
    ///   - store: Gemeinsamer Speicher für Zwischenstand und Pause; `nil` = nur in diesem Prozess.
    public init(
        clubID: @escaping @Sendable () -> String = { FitnessFirstOccupancyService.storedClubID },
        store: FitnessFirstStore? = nil,
        cacheDuration: TimeInterval = 15 * 60,
        now: @escaping @Sendable () -> Date = { .now },
        loader: @escaping Loader = { try await URLSession.shared.data(for: $0) }
    ) {
        self.clubID = clubID
        self.store = store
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
        let cached = cachedValue(clubID: id)
        if let cached {
            let age = date.timeIntervalSince(cached.fetchedAt)
            if age < (forceRefresh ? Self.minimumInterval : cacheDuration) { return cached }
        }
        // Während einer Pause nach einer Sperre: nichts abrufen, höchstens den Stand von heute zeigen.
        if isPaused(at: date) { return try fallback(cached, at: date) }
        guard let url = Self.url(clubID: id) else { throw GymOccupancyError.unavailable }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        do {
            let (body, response) = try await loader(request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                registerBlock(response, at: date)
                return try fallback(cached, at: date)
            }
            data = body
        } catch let error as GymOccupancyError {
            throw error
        } catch {
            return try fallback(cached, at: date)
        }
        let value = try parser.parse(data, fetchedAt: date)
        cache = (id, value)
        if let store, let stored = try? JSONEncoder().encode(StoredResponse(clubID: id, fetchedAt: date, body: data)) {
            store.defaults.set(stored, forKey: Self.cacheKey)
        }
        return value
    }

    /// Zwischenstand aus diesem Prozess oder, falls neuer, aus dem gemeinsamen Speicher.
    private func cachedValue(clubID id: String) -> GymWeekOccupancy? {
        let local = cache?.clubID == id ? cache?.value : nil
        guard let store, let data = store.defaults.data(forKey: Self.cacheKey),
              let stored = try? JSONDecoder().decode(StoredResponse.self, from: data), stored.clubID == id,
              stored.fetchedAt > (local?.fetchedAt ?? .distantPast),
              let shared = try? parser.parse(stored.body, fetchedAt: stored.fetchedAt)
        else { return local }
        cache = (id, shared)
        return shared
    }

    /// Ohne frische Daten taugt nur ein Stand von heute; ältere Werte wären „live“ falsch.
    private func fallback(_ cached: GymWeekOccupancy?, at date: Date) throws -> GymWeekOccupancy {
        guard let cached, Calendar.current.isDate(cached.fetchedAt, inSameDayAs: date) else {
            throw GymOccupancyError.unavailable
        }
        return cached
    }

    private func isPaused(at date: Date) -> Bool {
        if let pausedUntil, date < pausedUntil { return true }
        return store?.isPaused(at: date) ?? false
    }

    private func registerBlock(_ response: URLResponse, at date: Date) {
        guard let http = response as? HTTPURLResponse, FitnessFirstStore.isBlock(http.statusCode) else { return }
        pausedUntil = date.addingTimeInterval(FitnessFirstStore.pauseAfterBlock)
        store?.register(response, at: date)
    }
}

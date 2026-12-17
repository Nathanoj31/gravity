import Foundation

/// Lädt die Öffnungszeiten von der Fitness-First-Clubseite (Ideenliste 15.12.2026, Punkt 3).
///
/// Höchstens alle 12 Stunden ein Abruf; der letzte gute Stand liegt in `UserDefaults`, damit Home und die
/// Erinnerungen auch ohne Netz Zeiten haben. Klappt der Abruf oder das Lesen nicht, bleibt der alte Stand, und
/// der nächste Versuch kommt frühestens nach einer Stunde (nach einer Sperre der Website erst nach zwölf, siehe
/// `FitnessFirstStore`). Vorher hat jeder Aufruf (Home, Erinnerungen, Watch-Abgleich) sofort neu angefragt.
public actor FitnessFirstOpeningHoursService: GymOpeningHoursProviding {
    public typealias Loader = FitnessFirstOccupancyService.Loader

    static let cacheKey = "gym.openingHours.cache"
    static let lastAttemptKey = "gym.openingHours.lastAttempt"
    /// Abstand zwischen zwei Versuchen, wenn der letzte nicht geklappt hat.
    static let retryInterval: TimeInterval = 60 * 60

    private struct Cache: Codable {
        var slug: String
        var hours: GymOpeningHours
    }

    private let slug: @Sendable () -> String
    private let loader: Loader
    /// `UserDefaults` ist nicht `Sendable`: darum nur der Name der Suite (`nil` = Standard).
    private let suiteName: String?
    private let maxAge: TimeInterval
    private let now: @Sendable () -> Date
    private let parser = OpeningHoursParser()

    public init(
        slug: @escaping @Sendable () -> String = { FitnessFirstOpeningHoursService.storedSlug },
        suiteName: String? = nil,
        maxAge: TimeInterval = 12 * 60 * 60,
        now: @escaping @Sendable () -> Date = { .now },
        loader: @escaping Loader = { try await URLSession.shared.data(for: $0) }
    ) {
        self.slug = slug
        self.suiteName = suiteName
        self.maxAge = maxAge
        self.now = now
        self.loader = loader
    }

    /// Club-Seite aus den Einstellungen, sonst Ettlingen.
    public static var storedSlug: String {
        let stored = UserDefaults.standard.string(forKey: GymSettings.clubSlugKey)?
            .trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        return stored.isEmpty ? GymSettings.defaultClubSlug : stored
    }

    public static func url(slug: String) -> URL? {
        let allowed = slug.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        guard !allowed.isEmpty else { return nil }
        return URL(string: "https://www.fitnessfirst.de/clubs/\(allowed)")
    }

    public func cachedOpeningHours() async -> GymOpeningHours? {
        cache(for: slug())?.hours
    }

    public func openingHours(forceRefresh: Bool) async -> GymOpeningHours? {
        let current = slug()
        let cached = cache(for: current)
        let date = now()
        if !forceRefresh, let cached, date.timeIntervalSince(cached.hours.fetchedAt) < maxAge {
            return cached.hours
        }
        let store = FitnessFirstStore(suiteName: suiteName)
        if store.isPaused(at: date) { return cached?.hours }
        if !forceRefresh, let last = defaults.object(forKey: Self.lastAttemptKey + "." + current) as? Date,
           date.timeIntervalSince(last) < Self.retryInterval {
            return cached?.hours
        }
        defaults.set(date, forKey: Self.lastAttemptKey + "." + current)
        guard let fresh = await load(slug: current, store: store) else { return cached?.hours }
        if let data = try? JSONEncoder().encode(Cache(slug: current, hours: fresh)) {
            defaults.set(data, forKey: Self.cacheKey)
        }
        return fresh
    }

    private var defaults: UserDefaults {
        suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    private func cache(for slug: String) -> Cache? {
        guard let data = defaults.data(forKey: Self.cacheKey),
              let cache = try? JSONDecoder().decode(Cache.self, from: data), cache.slug == slug else { return nil }
        return cache
    }

    private func load(slug: String, store: FitnessFirstStore) async -> GymOpeningHours? {
        guard let url = Self.url(slug: slug) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await loader(request) else { return nil }
        store.register(response, at: now())
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
        guard let html = String(data: data, encoding: .utf8) else { return nil }
        return try? parser.parse(html, fetchedAt: now())
    }
}

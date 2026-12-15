import Foundation

/// Öffnungszeit eines Tages in Minuten seit Mitternacht (z. B. 6:00–23:00 = 360–1380).
public struct DayHours: Codable, Hashable, Sendable {
    public var opens: Int
    public var closes: Int

    public init(opens: Int, closes: Int) {
        self.opens = opens
        self.closes = closes
    }

    /// Ganzer Tag geschlossen.
    public static let closed = DayHours(opens: 0, closes: 0)

    public var isClosed: Bool { closes <= opens }

    /// „6:00 – 23:00“ bzw. „geschlossen“.
    public var text: String {
        isClosed ? String(localized: "geschlossen") : "\(Self.clock(opens)) – \(Self.clock(closes))"
    }

    /// „14:00“.
    public var closingText: String { Self.clock(closes) }

    public static func clock(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}

/// Abweichende Öffnungszeit an einem Datum, z. B. Heiligabend 9:00–14:00.
public struct SpecialHours: Codable, Hashable, Sendable, Identifiable {
    public var year: Int
    public var month: Int
    public var day: Int
    public var hours: DayHours

    public init(year: Int, month: Int, day: Int, hours: DayHours) {
        self.year = year
        self.month = month
        self.day = day
        self.hours = hours
    }

    public var id: String { "\(year)-\(month)-\(day)" }

    public func date(calendar: Calendar = .current) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    public func isOn(_ date: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return parts.year == year && parts.month == month && parts.day == day
    }
}

/// Öffnungszeiten des Gyms von der Clubseite: je Wochentag und Sondertage (Feiertage).
public struct GymOpeningHours: Codable, Hashable, Sendable {
    public var fetchedAt: Date
    /// Schlüssel = `GymWeekday.rawValue`.
    public var weekly: [String: DayHours]
    public var special: [SpecialHours]

    public init(fetchedAt: Date, weekly: [GymWeekday: DayHours], special: [SpecialHours]) {
        self.fetchedAt = fetchedAt
        self.weekly = Dictionary(uniqueKeysWithValues: weekly.map { ($0.key.rawValue, $0.value) })
        self.special = special.sorted { ($0.year, $0.month, $0.day) < ($1.year, $1.month, $1.day) }
    }

    public func regularHours(on weekday: GymWeekday) -> DayHours? {
        weekly[weekday.rawValue]
    }

    public func regularHours(on date: Date, calendar: Calendar = .current) -> DayHours? {
        regularHours(on: GymWeekday(date: date, calendar: calendar))
    }

    public func specialHours(on date: Date, calendar: Calendar = .current) -> SpecialHours? {
        special.first { $0.isOn(date, calendar: calendar) }
    }

    /// Was an diesem Tag gilt: Sondertag vor Wochentag.
    public func hours(on date: Date, calendar: Calendar = .current) -> DayHours? {
        specialHours(on: date, calendar: calendar)?.hours ?? regularHours(on: date, calendar: calendar)
    }

    /// Sondertag mit früherem Schluss (oder ganz zu) als sonst an diesem Wochentag.
    /// Spätere Öffnung allein zählt nicht: Abends trainieren geht dann trotzdem.
    public func closesEarly(on date: Date, calendar: Calendar = .current) -> SpecialHours? {
        guard let special = specialHours(on: date, calendar: calendar) else { return nil }
        guard let regular = regularHours(on: date, calendar: calendar) else { return special }
        if special.hours.isClosed { return regular.isClosed ? nil : special }
        return special.hours.closes < regular.closes ? special : nil
    }

    /// Sondertage ab heute (heute eingeschlossen), früheste zuerst.
    public func upcomingSpecial(from date: Date, calendar: Calendar = .current) -> [SpecialHours] {
        let today = calendar.startOfDay(for: date)
        return special.filter { ($0.date(calendar: calendar) ?? .distantPast) >= today }
    }

    /// Wochentage mit gleichen Zeiten zusammengefasst: „Mo – Fr 6:00 – 23:00“, „Sa, So 8:00 – 20:00“.
    public var weeklySummary: [(days: String, hours: DayHours)] {
        var groups: [(days: [GymWeekday], hours: DayHours)] = []
        for weekday in GymWeekday.allCases {
            guard let hours = regularHours(on: weekday) else { continue }
            let all = GymWeekday.allCases
            if let last = groups.last, last.hours == hours, let previous = last.days.last,
               all.firstIndex(of: previous).map({ $0 + 1 }) == all.firstIndex(of: weekday) {
                groups[groups.count - 1].days.append(weekday)
            } else {
                groups.append(([weekday], hours))
            }
        }
        return groups.map { group in
            let names = group.days.map(\.shortName)
            let label = switch names.count {
            case 1: names[0]
            case 2: "\(names[0]), \(names[1])"
            default: "\(names[0]) – \(names[names.count - 1])"
            }
            return (label, group.hours)
        }
    }
}

/// Liefert die Öffnungszeiten des Gyms. Fehler gibt es nach außen nicht: ohne Daten `nil`.
public protocol GymOpeningHoursProviding: Sendable {
    /// Gespeicherter Stand, sofort und ohne Netz.
    func cachedOpeningHours() async -> GymOpeningHours?
    /// Lädt neu, wenn der Stand älter als ein halber Tag ist (oder `forceRefresh`). Klappt das nicht,
    /// kommt der alte Stand bzw. `nil`.
    func openingHours(forceRefresh: Bool) async -> GymOpeningHours?
}

public extension GymSettings {
    /// Pfad der Clubseite, `https://www.fitnessfirst.de/clubs/<Name>`. Standard: Ettlingen.
    static let clubSlugKey = "gym.clubSlug"
    static let defaultClubSlug = "ettlingen"
}

/// Attrappe für Previews und Tests.
public struct PreviewOpeningHoursService: GymOpeningHoursProviding {
    public let value: GymOpeningHours?

    public init(value: GymOpeningHours? = PreviewOpeningHoursService.sample) {
        self.value = value
    }

    public func cachedOpeningHours() async -> GymOpeningHours? { value }
    public func openingHours(forceRefresh: Bool) async -> GymOpeningHours? { value }

    public static let sample = GymOpeningHours(
        fetchedAt: .now,
        weekly: [
            .mon: DayHours(opens: 360, closes: 1380), .tue: DayHours(opens: 360, closes: 1380),
            .wed: DayHours(opens: 360, closes: 1380), .thu: DayHours(opens: 360, closes: 1380),
            .fri: DayHours(opens: 360, closes: 1380), .sat: DayHours(opens: 480, closes: 1200),
            .sun: DayHours(opens: 480, closes: 1200),
        ],
        special: [
            SpecialHours(year: 2026, month: 12, day: 24, hours: DayHours(opens: 540, closes: 840)),
            SpecialHours(year: 2026, month: 12, day: 31, hours: DayHours(opens: 540, closes: 840)),
        ]
    )
}

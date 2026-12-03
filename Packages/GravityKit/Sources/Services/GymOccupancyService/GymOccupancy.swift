import Foundation

/// Wochentag, wie ihn die Auslastungs-Schnittstelle benennt (`mon` … `sun`).
public enum GymWeekday: String, CaseIterable, Codable, Identifiable, Sendable {
    case mon, tue, wed, thu, fri, sat, sun

    public var id: Self { self }

    public var shortName: String {
        switch self {
        case .mon: "Mo"
        case .tue: "Di"
        case .wed: "Mi"
        case .thu: "Do"
        case .fri: "Fr"
        case .sat: "Sa"
        case .sun: "So"
        }
    }

    /// Wochentag eines Datums (Gregorianisch: 1 = Sonntag).
    public init(date: Date, calendar: Calendar = .current) {
        let all: [GymWeekday] = [.sun, .mon, .tue, .wed, .thu, .fri, .sat]
        self = all[(calendar.component(.weekday, from: date) - 1) % 7]
    }
}

/// Auslastung in einer Stunde (SY-05).
public struct OccupancySlot: Hashable, Codable, Sendable, Identifiable {
    /// Stunde des Beginns, 0–23.
    public var hour: Int
    /// Auslastung in Prozent, 0–100.
    public var percentage: Int
    /// Stufe laut Website, z. B. `LOW` oder `NORMAL`.
    public var level: String?
    public var isCurrent: Bool
    public var isFuture: Bool

    public var id: Int { hour }

    public init(hour: Int, percentage: Int, level: String? = nil, isCurrent: Bool = false, isFuture: Bool = false) {
        self.hour = hour
        self.percentage = percentage
        self.level = level
        self.isCurrent = isCurrent
        self.isFuture = isFuture
    }
}

/// Auslastung einer Woche, je Wochentag stündlich (SY-05).
public struct GymWeekOccupancy: Hashable, Sendable {
    public var fetchedAt: Date
    public var days: [GymWeekday: [OccupancySlot]]

    public init(fetchedAt: Date, days: [GymWeekday: [OccupancySlot]]) {
        self.fetchedAt = fetchedAt
        self.days = days
    }

    /// Die laufende Stunde laut Website.
    public var current: OccupancySlot? {
        days.values.lazy.flatMap { $0 }.first { $0.isCurrent }
    }

    public func slots(on day: GymWeekday) -> [OccupancySlot] {
        (days[day] ?? []).sorted { $0.hour < $1.hour }
    }
}

/// Fehler beim Laden der Auslastung. Die Oberfläche zeigt dann nur „nicht verfügbar“.
public enum GymOccupancyError: LocalizedError, Equatable {
    case unavailable
    case unexpectedFormat

    public var errorDescription: String? {
        switch self {
        case .unavailable: "Die Auslastung ist gerade nicht verfügbar."
        case .unexpectedFormat: "Die Website liefert die Auslastung in einem unbekannten Format."
        }
    }
}

/// Liefert die Auslastung des Gyms (architecture.md, Abschnitt 5: `GymOccupancyService`).
public protocol GymOccupancyProviding: Sendable {
    /// - Parameter forceRefresh: Ignoriert den Zwischenspeicher, z. B. beim Herunterziehen.
    func weekOccupancy(forceRefresh: Bool) async throws -> GymWeekOccupancy
}

/// Einstellungen der Gym-Auslastung, gespeichert in `UserDefaults`.
public enum GymSettings {
    public static let clubIDKey = "gym.clubID"
    /// Fitness First Ettlingen.
    public static let defaultClubID = "1890994800"
}

public extension GymSettings {
    /// Gym-Auslastung im Home-Tab anzeigen (SE-04). Standard: an.
    static let isOccupancyEnabledKey = "gym.occupancyEnabled"
}

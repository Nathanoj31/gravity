import Foundation

/// Standort des Gyms für die Check-in-Erinnerung (SY-04).
public struct GymLocation: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double
    /// Radius in Metern. Klein halten: Im selben Gebäude liegt ein Supermarkt.
    public var radius: Double
    /// Adresse, wenn der Standort per Adresse gesucht wurde; sonst `nil` (aktueller Standort).
    public var address: String?

    public init(latitude: Double, longitude: Double, radius: Double = GymLocation.defaultRadius, address: String? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.radius = radius
        self.address = address
    }

    /// iOS meldet Regionen zuverlässig erst ab etwa 100 m.
    public static let defaultRadius: Double = 100
}

public enum CheckInError: LocalizedError, Equatable {
    case locationDenied
    case locationUnavailable
    case notificationsDenied
    case addressNotFound

    public var errorDescription: String? {
        switch self {
        case .locationDenied: "Gravity darf deinen Standort nicht verwenden. Das kannst du in den iOS-Einstellungen ändern."
        case .locationUnavailable: "Der Standort konnte gerade nicht bestimmt werden."
        case .notificationsDenied: "Gravity darf keine Mitteilungen senden. Das kannst du in den iOS-Einstellungen ändern."
        case .addressNotFound: "Zu dieser Adresse wurde nichts gefunden. Probiere Straße, Hausnummer und Ort."
        }
    }
}

/// Erinnerung „Training starten?“, sobald man beim Gym ankommt (SY-04).
///
/// Startet nie automatisch ein Training: Die Mitteilung öffnet nur den Start-Dialog.
@MainActor
public protocol CheckInReminding: AnyObject {
    var location: GymLocation? { get }
    var isEnabled: Bool { get }
    /// Prüft Gravity bei Ankunft die genaue Position (Standortzugriff „Immer“)? Sonst kann die
    /// Erinnerung bei grober Position auch weit weg vom Gym kommen.
    var checksExactPosition: Bool { get async }
    /// Bestimmt den aktuellen Standort, z. B. „Standort übernehmen“ im Gym.
    func currentLocation() async throws -> GymLocation
    /// Sucht Orte zu einer eingegebenen Adresse, z. B. „Pforzheimer Str. 50, Ettlingen“ (bester Treffer zuerst).
    func locations(forAddress address: String) async throws -> [GymLocation]
    /// Speichert den Standort, ohne die Erinnerung einzuschalten.
    func save(_ location: GymLocation)
    /// Speichert den Standort und plant die Erinnerung bei jedem Betreten.
    func enable(at location: GymLocation) async throws
    func disable()
}

/// Kennungen der Check-in-Mitteilung; der AppDelegate erkennt Antippen daran.
public enum CheckInNotification {
    public static let identifier = "gravity.check-in"
    public static let categoryIdentifier = "gravity.check-in"
    public static let startActionIdentifier = "gravity.check-in.start"
}

/// Attrappe für Previews und Tests.
@MainActor
public final class PreviewCheckInReminder: CheckInReminding {
    public private(set) var location: GymLocation?
    public private(set) var isEnabled = false
    public var checksExactPosition = true

    public init(location: GymLocation? = nil, isEnabled: Bool = false) {
        self.location = location
        self.isEnabled = isEnabled
    }

    public func currentLocation() async throws -> GymLocation {
        GymLocation(latitude: 48.9426, longitude: 8.4073)
    }

    public func locations(forAddress address: String) async throws -> [GymLocation] {
        [GymLocation(latitude: 48.9426, longitude: 8.4073, address: address)]
    }

    public func save(_ location: GymLocation) {
        self.location = location
    }

    public func enable(at location: GymLocation) async throws {
        self.location = location
        isEnabled = true
    }

    public func disable() {
        isEnabled = false
    }
}

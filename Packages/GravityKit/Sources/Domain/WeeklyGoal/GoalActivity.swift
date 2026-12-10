import Foundation

/// Ein Baustein des Wochenziels: Gym, eine Zuhause-Vorlage (z. B. Handstand) oder GtG.
///
/// Gespeichert über `key` („gym“, „gtg“, „routine.handstand“). Die Schlüssel sind stabil und dürfen sich nie ändern.
public enum GoalActivity: Hashable, Sendable, Identifiable {
    case gym
    case routine(String)
    case gtg

    private static let routinePrefix = "routine."

    public init?(key: String) {
        switch key {
        case "gym": self = .gym
        case "gtg": self = .gtg
        default:
            guard key.hasPrefix(Self.routinePrefix) else { return nil }
            let id = String(key.dropFirst(Self.routinePrefix.count))
            guard !id.isEmpty else { return nil }
            self = .routine(id)
        }
    }

    public var key: String {
        switch self {
        case .gym: "gym"
        case .gtg: "gtg"
        case .routine(let id): Self.routinePrefix + id
        }
    }

    public var id: String { key }

    public var isGym: Bool { self == .gym }

    /// Anzeigename, z. B. „Gym“, „Handstand“, „GtG“.
    public var name: String {
        switch self {
        case .gym: String(localized: "Gym")
        case .gtg: String(localized: "GtG")
        case .routine(let id): HomeRoutine.builtIn.first { $0.id == id }?.name ?? id.capitalized
        }
    }

    /// Kurzname für enge Stellen, z. B. die Wochenraster-Zeile.
    public var shortName: String {
        switch self {
        case .routine(HomeRoutine.handstand.id): String(localized: "Handst.")
        case .routine(HomeRoutine.saturday.id): String(localized: "Samstag")
        default: name
        }
    }

    /// Alle Bausteine, die das Wochenziel anbietet, in fester Reihenfolge.
    public static var all: [GoalActivity] {
        [.gym] + HomeRoutine.builtIn.map { .routine($0.id) } + [.gtg]
    }
}

extension GoalActivity: Codable {
    public init(from decoder: any Decoder) throws {
        let key = try decoder.singleValueContainer().decode(String.self)
        guard let activity = GoalActivity(key: key) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unbekannter Baustein \(key)"))
        }
        self = activity
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }
}

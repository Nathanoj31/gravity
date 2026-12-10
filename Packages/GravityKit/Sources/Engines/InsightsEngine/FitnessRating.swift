import Domain
import Foundation

/// Einstufung eines Fitnesswerts in fünf Stufen, von schwach bis sehr gut.
public enum FitnessRating: Int, Comparable, CaseIterable, Sendable {
    case low
    case belowAverage
    case average
    case aboveAverage
    case high

    public var title: String {
        switch self {
        case .low: "Niedrig"
        case .belowAverage: "Unterdurchschnittlich"
        case .average: "Durchschnittlich"
        case .aboveAverage: "Überdurchschnittlich"
        case .high: "Hoch"
        }
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Stufe eines Werts, bei dem höher besser ist. `bounds` sind die vier unteren Grenzen ab „Unterdurchschnittlich“.
    static func rate(_ value: Double, bounds: [Double]) -> Self {
        let reached = bounds.lastIndex { value >= $0 }.map { $0 + 1 } ?? 0
        return Self(rawValue: reached) ?? .low
    }
}

/// VO₂max-Einstufung nach Alter und Geschlecht (Richtwerte nach ACSM, gerundet).
public enum VO2MaxRating {
    /// Untere Grenzen von „Unterdurchschnittlich“ bis „Hoch“ je Altersgruppe (bis 29, 39, 49, 59, darüber).
    private static let male: [[Double]] = [
        [38, 42, 46, 51],
        [34, 38, 42, 48],
        [32, 36, 40, 45],
        [29, 33, 36, 41],
        [25, 29, 33, 37],
    ]
    private static let female: [[Double]] = [
        [31, 35, 39, 44],
        [29, 33, 36, 41],
        [27, 30, 33, 38],
        [24, 27, 30, 34],
        [21, 24, 27, 31],
    ]

    /// Ohne Alter gilt die Gruppe bis 39, ohne Geschlecht der Mittelwert beider Tabellen.
    public static func rating(_ value: Double, age: Int?, sex: HealthSex?) -> FitnessRating {
        FitnessRating.rate(value, bounds: bounds(age: age, sex: sex))
    }

    /// Untere Grenzen von „Unterdurchschnittlich“, „Durchschnittlich“, „Überdurchschnittlich“ und „Hoch“,
    /// z. B. für eine Skala mit Markierung.
    public static func bounds(age: Int?, sex: HealthSex?) -> [Double] {
        let group = min(max(((age ?? 35) - 20) / 10, 0), male.count - 1)
        return switch sex {
        case .male: male[group]
        case .female: female[group]
        case .other, nil: zip(male[group], female[group]).map { ($0 + $1) / 2 }
        }
    }
}

/// Ruhepuls-Einstufung: niedriger ist besser (allgemeine Richtwerte für Erwachsene).
public enum RestingHeartRateRating {
    public static func rating(_ beatsPerMinute: Double) -> FitnessRating {
        switch beatsPerMinute {
        case ..<55: .high
        case ..<62: .aboveAverage
        case ..<72: .average
        case ..<82: .belowAverage
        default: .low
        }
    }

    /// Text für den Ruhepuls: „Sehr gut“ statt „Hoch“, weil ein hoher Ruhepuls schlecht wäre.
    public static func title(_ rating: FitnessRating) -> String {
        switch rating {
        case .high: "Sehr gut"
        case .aboveAverage: "Gut"
        case .average: "Durchschnittlich"
        case .belowAverage: "Erhöht"
        case .low: "Hoch"
        }
    }
}

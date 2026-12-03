import Foundation

/// Gewichtseinheit für Anzeige und Eingabe (SE-01). Gespeichert wird immer in kg.
public enum WeightUnit: String, CaseIterable, Codable, Identifiable, Sendable {
    case kilograms
    case pounds

    public var id: Self { self }

    public var symbol: String {
        switch self {
        case .kilograms: "kg"
        case .pounds: "lbs"
        }
    }

    /// Anzeigeeinheiten pro kg.
    public var perKilogram: Double {
        switch self {
        case .kilograms: 1
        case .pounds: 2.204_622_621_8
        }
    }
}

/// Distanzeinheit für Anzeige und Eingabe (SE-01). Gespeichert wird immer in Metern.
public enum DistanceUnit: String, CaseIterable, Codable, Identifiable, Sendable {
    case kilometers
    case miles

    public var id: Self { self }

    public var symbol: String {
        switch self {
        case .kilometers: "km"
        case .miles: "mi"
        }
    }

    public var speedSymbol: String {
        switch self {
        case .kilometers: "km/h"
        case .miles: "mph"
        }
    }

    public var meters: Double {
        switch self {
        case .kilometers: 1_000
        case .miles: 1_609.344
        }
    }
}

/// Gewählte Einheiten, gespeichert in `UserDefaults` (SE-01).
///
/// Formatierung und Eingabe lesen sie bei jedem Aufruf. Ansichten, die sofort neu zeichnen sollen,
/// beobachten die Schlüssel per `@AppStorage`.
public enum GravityUnits {
    public static let weightKey = "settings.weightUnit"
    public static let distanceKey = "settings.distanceUnit"

    public static var weight: WeightUnit {
        UserDefaults.standard.string(forKey: weightKey).flatMap(WeightUnit.init(rawValue:)) ?? .kilograms
    }

    public static var distance: DistanceUnit {
        UserDefaults.standard.string(forKey: distanceKey).flatMap(DistanceUnit.init(rawValue:)) ?? .kilometers
    }

    /// Gewichtsschritt in Anzeigeeinheiten: 2,5 kg werden bei lbs zu 5 lbs.
    public static func displayStep(forKilograms step: Double, unit: WeightUnit = weight) -> Double {
        guard unit == .pounds else { return step }
        let converted = step * unit.perKilogram
        let rounded = (converted / 2.5).rounded() * 2.5
        return max(rounded, step < 1 ? 0.5 : 2.5)
    }
}

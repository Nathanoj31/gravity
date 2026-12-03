import Foundation

/// Einheit, in der Distanzen angezeigt werden (SE-01). Gespeichert wird immer in Metern.
public enum DistanceUnit: String, CaseIterable, Codable, Sendable {
    case kilometers
    case miles

    public static let metersPerMile = 1_609.344

    public var symbol: String {
        switch self {
        case .kilometers: "km"
        case .miles: "mi"
        }
    }

    /// Rechnet einen gespeicherten Meter-Wert in diese Einheit um.
    public func value(fromMeters meters: Double) -> Double {
        switch self {
        case .kilometers: meters / 1_000
        case .miles: meters / Self.metersPerMile
        }
    }

    /// Rechnet einen eingegebenen Wert dieser Einheit in Meter um.
    public func meters(from value: Double) -> Double {
        switch self {
        case .kilometers: value * 1_000
        case .miles: value * Self.metersPerMile
        }
    }
}

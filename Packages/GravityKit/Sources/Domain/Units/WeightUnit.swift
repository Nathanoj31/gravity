import Foundation

/// Einheit, in der Gewichte angezeigt werden (SE-01). Gespeichert wird immer in Kilogramm.
public enum WeightUnit: String, CaseIterable, Codable, Sendable {
    case kilograms
    case pounds

    public static let poundsPerKilogram = 2.204_622_621_8

    public var symbol: String {
        switch self {
        case .kilograms: "kg"
        case .pounds: "lbs"
        }
    }

    /// Rechnet einen gespeicherten Kilogramm-Wert in diese Einheit um.
    public func value(fromKilograms kilograms: Double) -> Double {
        switch self {
        case .kilograms: kilograms
        case .pounds: kilograms * Self.poundsPerKilogram
        }
    }

    /// Rechnet einen eingegebenen Wert dieser Einheit in Kilogramm um.
    public func kilograms(from value: Double) -> Double {
        switch self {
        case .kilograms: value
        case .pounds: value / Self.poundsPerKilogram
        }
    }
}

import Foundation

/// Art eines Eingabewerts mit Schrittweite, Wertebereich, Anzeige und Eingabe (WO-04).
///
/// Werte werden in Speichereinheiten übergeben (kg, s, m, m/s) und nur für die Anzeige
/// umgerechnet, z. B. Meter in km oder m/s in km/h.
public enum MetricKind: Hashable, Sendable {
    /// Gewicht in kg mit dem Schritt des Geräts (EX-07).
    case weight(step: Double)
    case reps
    case seconds
    case meters
    /// Steigung in Prozent.
    case incline
    case speed
    case watts
    case level

    public var title: String {
        switch self {
        case .weight: String(localized: "Gewicht")
        case .reps: String(localized: "Wdh.")
        case .seconds: String(localized: "Dauer")
        case .meters: String(localized: "Distanz")
        case .incline: String(localized: "Steigung")
        case .speed: String(localized: "Tempo")
        case .watts: String(localized: "Watt")
        case .level: String(localized: "Stufe")
        }
    }

    public var unit: String {
        switch self {
        case .weight: GravityUnits.weight.symbol
        case .reps: "Wdh."
        case .seconds: "min"
        case .meters: GravityUnits.distance.symbol
        case .incline: "%"
        case .speed: GravityUnits.distance.speedSymbol
        case .watts: "W"
        case .level: ""
        }
    }

    /// Schritt in Anzeigeeinheiten.
    public var step: Double {
        switch self {
        case .weight(let step): GravityUnits.displayStep(forKilograms: step > 0 ? step : 2.5)
        case .reps, .level: 1
        case .seconds: 15
        case .meters: 0.1
        case .incline: 0.5
        case .speed: 0.1
        case .watts: 5
        }
    }

    /// Wertebereich des Scroll-Rads in Anzeigeeinheiten.
    public var range: ClosedRange<Double> {
        switch self {
        case .weight: GravityUnits.weight == .pounds ? 0...900 : 0...400
        case .reps: 0...100
        case .seconds: 0...10_800
        case .meters: 0...50
        case .incline: 0...30
        case .speed: 0...30
        case .watts: 0...800
        case .level: 0...30
        }
    }

    public func toDisplay(_ stored: Double) -> Double {
        switch self {
        case .weight: stored * GravityUnits.weight.perKilogram
        case .meters: stored / GravityUnits.distance.meters
        case .speed: stored * 3_600 / GravityUnits.distance.meters
        case .reps, .seconds, .incline, .watts, .level: stored
        }
    }

    public func toStored(_ display: Double) -> Double {
        switch self {
        case .weight: display / GravityUnits.weight.perKilogram
        case .meters: display * GravityUnits.distance.meters
        case .speed: display * GravityUnits.distance.meters / 3_600
        case .reps, .seconds, .incline, .watts, .level: display
        }
    }

    /// Wert ohne Einheit für Eingabefelder, z. B. `82,5`, `8` oder `12:30`.
    public func format(_ stored: Double) -> String {
        switch self {
        case .seconds: GravityFormat.clock(stored)
        case .reps, .level: "\(Int(stored.rounded()))"
        case .weight, .meters, .incline, .speed, .watts: GravityFormat.number(toDisplay(stored))
        }
    }

    /// Liest eine Eingabe. Dauer akzeptiert `m:ss`, `h:mm:ss` oder Minuten als Zahl.
    /// - Returns: Wert in Speichereinheit oder `nil` bei ungültiger Eingabe.
    public func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !trimmed.isEmpty else { return nil }
        if self == .seconds {
            return Self.parseClock(trimmed)
        }
        guard let value = Double(trimmed), value >= 0 else { return nil }
        return toStored(value)
    }

    /// Nächster Wert beim Antippen von + bzw. −, eingerastet auf den Schritt.
    public func stepped(_ stored: Double?, increase: Bool) -> Double {
        let display = stored.map(toDisplay)
        let next = Self.snap(display, step: step, increase: increase)
        return toStored(min(next, range.upperBound))
    }

    /// Werte für das Scroll-Rad in Speichereinheit.
    ///
    /// Höchstens `maxWheelCount` Einträge: Bei feinen Schritten (z. B. 0,25 kg bis 400 kg wären 1.600 Zeilen)
    /// wird der Abstand vergrößert, damit das Rad flüssig bleibt. Genaue Werte gehen über das Textfeld.
    public var wheelValues: [Double] {
        let range = range
        var step = step
        while (range.upperBound - range.lowerBound) / step > Double(Self.maxWheelCount) {
            step *= 2
        }
        let count = Int((range.upperBound - range.lowerBound) / step) + 1
        // Einheit nur einmal lesen statt für jede Zeile (UserDefaults).
        let factor = toStored(1)
        return (0..<count).map { (range.lowerBound + Double($0) * step) * factor }
    }

    /// Obergrenze für die Zeilen im Scroll-Rad.
    public static let maxWheelCount = 1_000

    private static func snap(_ value: Double?, step: Double, increase: Bool) -> Double {
        guard let value else { return increase ? step : 0 }
        let units = value / step
        let snapped = increase ? (units + 1e-9).rounded(.down) + 1 : (units - 1e-9).rounded(.up) - 1
        return max(snapped * step, 0)
    }

    private static func parseClock(_ text: String) -> Double? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Double($0) }
        guard !numbers.isEmpty, numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }) else { return nil }
        switch numbers.count {
        case 1: return numbers[0] * 60
        case 2: return numbers[0] * 60 + numbers[1]
        case 3: return numbers[0] * 3_600 + numbers[1] * 60 + numbers[2]
        default: return nil
        }
    }
}

import Foundation

/// Einheitliche deutsche Formatierung von Zahlen, Gewichten, Zeiten und Distanzen.
/// Gespeichert wird immer in kg, m und s; angezeigt in den Einheiten aus den Einstellungen (SE-01, `GravityUnits`).
public enum GravityFormat {
    public static let locale = Locale(identifier: "de_DE")

    /// Zahl mit höchstens `maxFractionDigits` Nachkommastellen, z. B. `82,5`.
    public static func number(_ value: Double, maxFractionDigits: Int = 2) -> String {
        value.formatted(.number.precision(.fractionLength(0...maxFractionDigits)).locale(locale))
    }

    /// Gewicht mit Einheit, z. B. `82,5 kg` oder `181,9 lbs`.
    public static func weight(_ kilograms: Double, unit: WeightUnit = GravityUnits.weight) -> String {
        let value = kilograms * unit.perKilogram
        return "\(number(unit == .kilograms ? value : (value * 10).rounded() / 10)) \(unit.symbol)"
    }

    /// Volumen ohne Nachkommastellen mit Tausenderpunkt, z. B. `12.450 kg`.
    public static func volume(_ kilograms: Double, unit: WeightUnit = GravityUnits.weight) -> String {
        "\(number((kilograms * unit.perKilogram).rounded(), maxFractionDigits: 0)) \(unit.symbol)"
    }

    /// Dauer als `m:ss` bzw. `h:mm:ss`.
    public static func clock(_ seconds: TimeInterval) -> String {
        let total = max(Int(seconds.rounded()), 0)
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// Dauer in Worten, z. B. `1 h 05 min` oder `48 min`.
    public static func duration(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(Int((seconds / 60).rounded()), 0)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return hours > 0 ? String(format: "%d h %02d min", hours, minutes) : "\(minutes) min"
    }

    /// Distanz, z. B. `2,4 km` oder `1,5 mi`.
    public static func distance(_ meters: Double, unit: DistanceUnit = GravityUnits.distance) -> String {
        "\(number(meters / unit.meters)) \(unit.symbol)"
    }

    /// Datum wie `Mi., 3. Dez. 2026`.
    public static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().locale(locale))
    }

    /// Uhrzeit wie `18:30`.
    public static func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(locale))
    }

    /// Monat wie `Dezember 2026` für Abschnittsüberschriften.
    public static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year().locale(locale))
    }
}

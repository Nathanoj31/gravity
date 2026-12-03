import Foundation

/// Einheitliche deutsche Formatierung von Zahlen, Gewichten, Zeiten und Distanzen.
/// Gespeichert wird immer in kg, m und s; die Umrechnung für lbs/mi folgt mit den Einstellungen (SE-01, M7).
public enum GravityFormat {
    public static let locale = Locale(identifier: "de_DE")

    /// Zahl mit höchstens `maxFractionDigits` Nachkommastellen, z. B. `82,5`.
    public static func number(_ value: Double, maxFractionDigits: Int = 2) -> String {
        value.formatted(.number.precision(.fractionLength(0...maxFractionDigits)).locale(locale))
    }

    /// Gewicht mit Einheit, z. B. `82,5 kg`.
    public static func weight(_ kilograms: Double) -> String {
        "\(number(kilograms)) kg"
    }

    /// Volumen ohne Nachkommastellen mit Tausenderpunkt, z. B. `12.450 kg`.
    public static func volume(_ kilograms: Double) -> String {
        "\(number(kilograms.rounded(), maxFractionDigits: 0)) kg"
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

    /// Distanz in km, z. B. `2,4 km`.
    public static func distance(_ meters: Double) -> String {
        "\(number(meters / 1_000)) km"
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

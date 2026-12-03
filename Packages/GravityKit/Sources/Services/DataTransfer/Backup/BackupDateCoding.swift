import Foundation

/// Datumsformat im Backup: ISO 8601 in UTC mit Millisekunden, z. B. `2026-12-03T18:30:05.120Z`.
///
/// Gerundet wird auf ganze Millisekunden. Dadurch liefert Einlesen und erneutes Schreiben
/// exakt dieselben Werte, und die Datei bleibt für Menschen lesbar.
enum BackupDateCoding {
    static func string(from date: Date) -> String {
        let milliseconds = (date.timeIntervalSince1970 * 1_000).rounded()
        let seconds = (milliseconds / 1_000).rounded(.down)
        let fraction = Int(milliseconds - seconds * 1_000)
        let base = Date(timeIntervalSince1970: seconds).formatted(.iso8601)
        return String(base.dropLast()) + String(format: ".%03dZ", fraction)
    }

    /// Liest ISO 8601 mit oder ohne Sekundenbruchteil.
    static func date(from string: String) throws -> Date {
        var base = string
        var fraction = 0.0
        if let dot = string.firstIndex(of: ".") {
            let digits = string[string.index(after: dot)...].prefix(while: \.isNumber)
            fraction = Double("0.\(digits)") ?? 0
            base = String(string[..<dot]) + string[digits.endIndex...]
        }
        let date = try Date(base, strategy: .iso8601)
        let milliseconds = (date.timeIntervalSince1970 * 1_000 + fraction * 1_000).rounded()
        return Date(timeIntervalSince1970: milliseconds / 1_000)
    }

    static var encoding: JSONEncoder.DateEncodingStrategy {
        .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(string(from: date))
        }
    }

    static var decoding: JSONDecoder.DateDecodingStrategy {
        .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            do {
                return try date(from: text)
            } catch {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Ungültiges Datum: \(text)")
            }
        }
    }
}

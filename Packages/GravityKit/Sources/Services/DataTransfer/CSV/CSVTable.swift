import Foundation

/// Einfache CSV-Tabelle im Format, das ein deutsches Excel oder Numbers direkt öffnet:
/// Semikolon als Trenner, Dezimalkomma, UTF-8 mit BOM.
struct CSVTable {
    let header: [String]
    private(set) var rows: [[String]] = []

    init(header: [String]) {
        self.header = header
    }

    mutating func append(_ row: [String]) {
        rows.append(row)
    }

    var data: Data {
        let lines = ([header] + rows).map { row in
            row.map(Self.escaped).joined(separator: ";")
        }
        return Data(("\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n").utf8)
    }

    private static func escaped(_ field: String) -> String {
        guard field.contains(where: { [";", "\"", "\n", "\r"].contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

/// Feldformate für CSV-Zellen.
enum CSVField {
    private static let decimal: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 3
        return formatter
    }()

    static func number(_ value: Double?) -> String {
        guard let value else { return "" }
        return decimal.string(from: NSNumber(value: value)) ?? ""
    }

    static func number(_ value: Int?) -> String {
        value.map(String.init) ?? ""
    }

    static func day(_ date: Date?) -> String {
        date?.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()) ?? ""
    }

    static func time(_ date: Date?) -> String {
        guard let date else { return "" }
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
    }
}

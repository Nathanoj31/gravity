import Foundation

/// Einstellungen eines Geräts, die man sich sonst merken muss, z. B. „Sitz 4“ oder „Lehne 2“ (EX-12).
///
/// Jede Einstellung hat einen kurzen Namen und einen freien Wert (Zahl, Buchstabe oder Wort wie „oben“).
/// Gespeichert wird die Liste als JSON-Text am Gerät bzw. an der Übung.
public struct MachineSettings: Hashable, Sendable {
    public struct Item: Hashable, Codable, Sendable, Identifiable {
        public var id = UUID()
        public var name: String
        public var value: String

        public init(name: String, value: String) {
            self.name = name
            self.value = value
        }

        private enum CodingKeys: String, CodingKey {
            case name = "n"
            case value = "v"
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            name = try container.decode(String.self, forKey: .name)
            value = try container.decode(String.self, forKey: .value)
        }

        public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(name, forKey: .name)
            try container.encode(value, forKey: .value)
        }
    }

    /// Übliche Einstellungen an Geräten, als Vorschläge beim Anlegen.
    public static let suggestedNames = [
        "Sitz",
        "Lehne",
        "Polster",
        "Griff",
        "Hebel",
        "Fußplatte",
        "Bewegungsbereich",
    ]

    public var items: [Item]

    public init(items: [Item] = []) {
        self.items = items
    }

    /// Liest den gespeicherten Text; Unlesbares ergibt eine leere Liste.
    public init(storage: String?) {
        guard let data = storage?.data(using: .utf8),
              let items = try? JSONDecoder().decode([Item].self, from: data) else {
            self.items = []
            return
        }
        self.items = items
    }

    /// Nur ausgefüllte Einstellungen, ohne Leerzeichen am Rand.
    public var filled: [Item] {
        items.compactMap { item in
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = item.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !value.isEmpty else { return nil }
            var trimmed = item
            trimmed.name = name
            trimmed.value = value
            return trimmed
        }
    }

    public var isEmpty: Bool {
        filled.isEmpty
    }

    /// Text zum Speichern; `nil`, wenn nichts ausgefüllt ist.
    public var storageString: String? {
        let filled = filled
        guard !filled.isEmpty, let data = try? JSONEncoder().encode(filled) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Kurzfassung für Karte und Pause, z. B. „Sitz 4 · Lehne 2“.
    public var summary: String {
        filled.map { "\($0.name) \($0.value)" }.joined(separator: " · ")
    }
}

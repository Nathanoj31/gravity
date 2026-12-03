import Foundation

/// Suche nach Übungen und Trainings (EX-04, NAV-02): unabhängig von Groß-/Kleinschreibung,
/// Umlauten und Wortreihenfolge. „bankdr“ findet „Bankdrücken“, „curl kurz“ findet „Kurzhantel-Curls“.
public enum TextSearch {
    public static func normalized(_ text: String) -> String {
        text
            .replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "de_DE"))
            .lowercased()
    }

    /// Alle Wörter der Anfrage müssen im Text vorkommen. Eine leere Anfrage passt immer.
    public static func matches(_ text: String, query: String) -> Bool {
        let tokens = normalized(query).split(whereSeparator: \.isWhitespace)
        guard !tokens.isEmpty else { return true }
        let haystack = normalized(text)
        return tokens.allSatisfy { haystack.contains($0) }
    }
}

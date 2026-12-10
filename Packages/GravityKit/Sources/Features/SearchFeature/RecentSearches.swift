import Foundation

/// Die letzten Suchbegriffe, neueste zuerst, gespeichert als Zeilen in den UserDefaults.
struct RecentSearches {
    static let storageKey = "search.recentTerms"
    static let limit = 5

    private(set) var terms: [String]

    init(data: String) {
        terms = data.split(separator: "\n").map(String.init)
    }

    var data: String {
        terms.joined(separator: "\n")
    }

    /// Setzt den Begriff nach vorn; leere Begriffe und Dubletten (ohne Groß-/Kleinschreibung) zählen nicht.
    mutating func add(_ term: String) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        remove(trimmed)
        terms.insert(trimmed, at: 0)
        terms = Array(terms.prefix(Self.limit))
    }

    mutating func remove(_ term: String) {
        terms.removeAll { $0.localizedCaseInsensitiveCompare(term) == .orderedSame }
    }
}

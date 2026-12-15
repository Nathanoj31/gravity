import Foundation

/// Liest die Öffnungszeiten aus dem HTML der Fitness-First-Clubseite (`/clubs/<Name>`).
///
/// Es gibt dafür keine Schnittstelle. Die Seite ist ein Drupal-Auftritt mit zwei Blöcken:
/// `block-views-block-club-opening-times-block-1` (Wochentage) und
/// `block-views-block-club-opening-times-holidays-block-1` (Sondertage, „Donnerstag, 24.12.2026“).
/// Je Eintrag stehen zwei Absätze `<p class="coh-paragraph">`: Tag und „9:00 - 14:00“.
/// Ändert sich das, wirft der Parser `unexpectedFormat` und Gravity zeigt einfach keine Zeiten.
public struct OpeningHoursParser: Sendable {
    public init() {}

    static let weeklyBlockID = "club-opening-times-block-1"
    static let holidaysBlockID = "club-opening-times-holidays-block-1"

    public func parse(_ html: String, fetchedAt: Date = .now) throws -> GymOpeningHours {
        var weekly: [GymWeekday: DayHours] = [:]
        for (label, value) in pairs(in: block(Self.weeklyBlockID, in: html)) {
            guard let hours = Self.hours(from: value) else { continue }
            for weekday in Self.weekdays(in: label) { weekly[weekday] = hours }
        }
        var special: [SpecialHours] = []
        for (label, value) in pairs(in: block(Self.holidaysBlockID, in: html)) {
            guard let hours = Self.hours(from: value), let date = Self.date(in: label),
                  let year = date.year, let month = date.month, let day = date.day else { continue }
            special.append(SpecialHours(year: year, month: month, day: day, hours: hours))
        }
        guard !weekly.isEmpty || !special.isEmpty else { throw GymOccupancyError.unexpectedFormat }
        return GymOpeningHours(fetchedAt: fetchedAt, weekly: weekly, special: special)
    }

    // MARK: - HTML

    /// Text des Blocks bis zum nächsten Drupal-Block (höchstens 60 000 Zeichen).
    private func block(_ id: String, in html: String) -> Substring {
        guard let start = html.range(of: "block-views-block-\(id)\"") else { return "" }
        let rest = html[start.upperBound...]
        let limit = rest.index(rest.startIndex, offsetBy: 60_000, limitedBy: rest.endIndex) ?? rest.endIndex
        let window = rest[..<limit]
        if let next = window.range(of: "id=\"block-") {
            return window[..<next.lowerBound]
        }
        return window
    }

    private static let paragraph = try? NSRegularExpression(
        pattern: #"<p[^>]*class="[^"]*coh-paragraph[^"]*"[^>]*>(.*?)</p>"#,
        options: [.dotMatchesLineSeparators, .caseInsensitive]
    )
    private static let tag = try? NSRegularExpression(pattern: "<[^>]+>")

    /// Je `<article>` die Absätze; die ersten beiden sind Tag und Zeit.
    private func pairs(in block: Substring) -> [(String, String)] {
        let articles = block.components(separatedBy: "<article")
        let sources = articles.count > 1 ? Array(articles.dropFirst()) : [String(block)]
        return sources.compactMap { article in
            let texts = Self.paragraphs(in: article)
            guard texts.count >= 2 else { return nil }
            return (texts[0], texts[1])
        }
    }

    static func paragraphs(in html: String) -> [String] {
        guard let paragraph else { return [] }
        let range = NSRange(html.startIndex..., in: html)
        return paragraph.matches(in: html, range: range).compactMap { match in
            guard let inner = Range(match.range(at: 1), in: html) else { return nil }
            return clean(String(html[inner]))
        }
        .filter { !$0.isEmpty }
    }

    static func clean(_ text: String) -> String {
        var result = text
        if let tag {
            result = tag.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: " ")
        }
        for (entity, value) in ["&nbsp;": " ", "&amp;": "&", "&ndash;": "–", "&#8211;": "–", "&#x2013;": "–"] {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        return result.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: - Werte

    private static let names: [(String, GymWeekday)] = [
        ("montag", .mon), ("dienstag", .tue), ("mittwoch", .wed), ("donnerstag", .thu),
        ("freitag", .fri), ("samstag", .sat), ("sonntag", .sun),
    ]

    /// „Montag“ → [.mon]; „Montag - Freitag“ → Mo bis Fr.
    static func weekdays(in label: String) -> [GymWeekday] {
        let lower = label.lowercased()
        let found = names
            .compactMap { name, day in lower.range(of: name).map { ($0.lowerBound, day) } }
            .sorted { $0.0 < $1.0 }
            .map(\.1)
        guard found.count == 2, lower.contains("-") || lower.contains("–") || lower.contains(" bis "),
              let first = GymWeekday.allCases.firstIndex(of: found[0]),
              let last = GymWeekday.allCases.firstIndex(of: found[1]), first < last else { return found }
        return Array(GymWeekday.allCases[first...last])
    }

    private static let timeRange = try? NSRegularExpression(pattern: #"(\d{1,2})[:.](\d{2})\s*(?:-|–|bis)\s*(\d{1,2})[:.](\d{2})"#)
    private static let dateFormat = try? NSRegularExpression(pattern: #"(\d{1,2})\.(\d{1,2})\.(\d{4})"#)

    /// „9:00 - 14:00“ → 540–840; „geschlossen“ → `.closed`.
    static func hours(from text: String) -> DayHours? {
        if text.lowercased().contains("geschlossen") { return .closed }
        guard let timeRange,
              let match = timeRange.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        let parts = (1...4).compactMap { Range(match.range(at: $0), in: text).flatMap { Int(text[$0]) } }
        guard parts.count == 4, parts[0] <= 24, parts[2] <= 24, parts[1] < 60, parts[3] < 60 else { return nil }
        return DayHours(opens: parts[0] * 60 + parts[1], closes: parts[2] * 60 + parts[3])
    }

    /// „Donnerstag, 24.12.2026“ → Jahr 2026, Monat 12, Tag 24.
    static func date(in text: String) -> DateComponents? {
        guard let dateFormat,
              let match = dateFormat.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        let parts = (1...3).compactMap { Range(match.range(at: $0), in: text).flatMap { Int(text[$0]) } }
        guard parts.count == 3, (1...31).contains(parts[0]), (1...12).contains(parts[1]) else { return nil }
        return DateComponents(year: parts[2], month: parts[1], day: parts[0])
    }
}

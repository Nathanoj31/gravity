import Foundation

/// Aufsummierte Werte einer Woche, ein Punkt je Tag (wie Bevels „diese Woche gegen Vorwoche“).
///
/// Für die laufende Woche endet die Reihe am heutigen Tag, damit die Linie nicht flach in die Zukunft läuft.
public enum CumulativeWeek {
    /// - Parameters:
    ///   - entries: Werte mit Datum, z. B. Volumen je Training.
    ///   - week: Wochenzeitraum (Montag bis Sonntag).
    ///   - until: Letzter Tag, der noch gezeigt wird; `nil` für die ganze Woche.
    public static func values(
        _ entries: [DatedValue],
        week: DateInterval,
        until: Date? = nil,
        calendar: Calendar = .gravity
    ) -> [Double] {
        let days = calendar.dateComponents([.day], from: week.start, to: week.end).day ?? 7
        var perDay = Array(repeating: 0.0, count: max(days, 1))
        for entry in entries where week.contains(entry.date) {
            let day = calendar.dateComponents([.day], from: week.start, to: entry.date).day ?? 0
            perDay[min(max(day, 0), perDay.count - 1)] += entry.value
        }
        var shown = perDay.count
        if let until, week.contains(until) {
            shown = (calendar.dateComponents([.day], from: week.start, to: until).day ?? 0) + 1
        }
        var total = 0.0
        return perDay.prefix(shown).map { value in
            total += value
            return total
        }
    }
}

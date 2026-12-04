import Foundation

/// Übersetzt die Antwort von `/club/api/usage/week/<Club-ID>` in `GymWeekOccupancy` (SY-05).
///
/// Die Schnittstelle ist inoffiziell. Der Parser ist deshalb bewusst nachsichtig: Er sucht die
/// Wochentage (`mon` … `sun`) auf oberster Ebene oder etwas tiefer und nimmt aus jedem
/// Tag die erste Liste, deren Einträge eine Startzeit und eine Prozentzahl haben (auch verschachtelt).
/// Fehlt beides überall, gilt das Format als geändert.
public struct OccupancyParser: Sendable {
    public init() {}

    public func parse(_ data: Data, fetchedAt: Date = .now) throws -> GymWeekOccupancy {
        guard let root = try? JSONSerialization.jsonObject(with: data) else {
            throw GymOccupancyError.unexpectedFormat
        }
        guard let week = weekDictionary(in: root) else { throw GymOccupancyError.unexpectedFormat }

        var days: [GymWeekday: [OccupancySlot]] = [:]
        for weekday in GymWeekday.allCases {
            guard let value = week[weekday.rawValue] else { continue }
            let slots = entries(in: value).compactMap(slot(from:))
            if !slots.isEmpty { days[weekday] = slots }
        }
        guard !days.isEmpty else { throw GymOccupancyError.unexpectedFormat }
        return GymWeekOccupancy(fetchedAt: fetchedAt, days: days)
    }

    // MARK: - Struktur finden

    /// Das Objekt mit mindestens einem Wochentag als Schlüssel.
    private func weekDictionary(in value: Any, depth: Int = 0) -> [String: Any]? {
        if let dictionary = value as? [String: Any] {
            if GymWeekday.allCases.contains(where: { dictionary[$0.rawValue] != nil }) { return dictionary }
            guard depth < 2 else { return nil }
            for child in dictionary.values {
                if let found = weekDictionary(in: child, depth: depth + 1) { return found }
            }
        }
        return nil
    }

    /// Die stündlichen Einträge eines Tages: direkt eine Liste oder die erste passende Liste darin,
    /// auch eine oder zwei Ebenen tiefer. Fitness First liefert z. B. `"mon": { "data": { "items": [...] } }`.
    private func entries(in value: Any, depth: Int = 0) -> [[String: Any]] {
        if let list = value as? [[String: Any]] { return list }
        guard let dictionary = value as? [String: Any] else { return [] }
        for key in ["items", "usage", "hours", "data", "entries"] {
            if let list = dictionary[key] as? [[String: Any]] { return list }
        }
        for child in dictionary.values {
            if let list = child as? [[String: Any]], list.contains(where: { slot(from: $0) != nil }) { return list }
        }
        guard depth < 2 else { return [] }
        for child in dictionary.values where child is [String: Any] {
            let list = entries(in: child, depth: depth + 1)
            if list.contains(where: { slot(from: $0) != nil }) { return list }
        }
        return []
    }

    // MARK: - Einträge

    private func slot(from entry: [String: Any]) -> OccupancySlot? {
        guard let hour = hour(from: entry["startTime"] ?? entry["start"] ?? entry["hour"]),
              let percentage = number(from: entry["percentage"] ?? entry["percent"] ?? entry["value"])
        else { return nil }
        return OccupancySlot(
            hour: hour,
            percentage: min(max(Int(percentage.rounded()), 0), 100),
            level: entry["level"] as? String,
            isCurrent: bool(from: entry["isCurrent"]),
            isFuture: bool(from: entry["isFuture"])
        )
    }

    /// Stunde aus „18:00“, „18:00:00“, einer ISO-Zeit wie „2026-12-03T18:00:00+01:00“ oder einer Zahl.
    func hour(from value: Any?) -> Int? {
        if let number = value as? NSNumber {
            let hour = number.intValue
            return (0..<24).contains(hour) ? hour : nil
        }
        guard let text = value as? String else { return nil }
        let time = text.split(separator: "T").last.map(String.init) ?? text
        guard let hour = Int(time.prefix { $0.isNumber }), (0..<24).contains(hour) else { return nil }
        return hour
    }

    private func number(from value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    private func bool(from value: Any?) -> Bool {
        if let flag = value as? Bool { return flag }
        if let number = value as? NSNumber { return number.boolValue }
        if let text = value as? String { return text.lowercased() == "true" }
        return false
    }
}

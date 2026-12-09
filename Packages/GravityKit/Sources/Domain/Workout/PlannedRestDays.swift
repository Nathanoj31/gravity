import Foundation

/// Bewusst geplante Ruhetage (Urlaub, krank, Deload), die die Serie nicht brechen (AN-05).
///
/// Regel: Ein Ruhetag ist ein Tag, an dem kein Training möglich ist. Bleiben in einer Woche weniger freie Tage
/// als das Wochenziel, sinkt das Ziel dieser Woche auf die freien Tage. Ist die ganze Woche Ruhe, überbrückt
/// sie die Serie (zählt nicht mit, bricht sie aber auch nicht). Normale Ruhetage zwischen den Trainings
/// ändern also nichts, nur längere Pausen.
///
/// Gespeichert als Text in `UserDefaults` (`storageKey`), damit Views ihn per `@AppStorage` beobachten können:
/// Tage als „2026-12-24“, durch Komma getrennt. Kein Schema-Wechsel nötig.
public struct PlannedRestDays: Hashable, Sendable {
    public static let storageKey = "analytics.plannedRestDays"
    /// Ruhetage, die älter sind, werden beim Speichern verworfen.
    public static let keptDays = 400

    /// Tage als „yyyy-MM-dd“.
    public private(set) var keys: Set<String>

    public init(keys: Set<String> = []) {
        self.keys = keys
    }

    /// Liest den gespeicherten Text, z. B. „2026-12-24,2026-12-25“.
    public init(storage: String) {
        keys = Set(storage.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }.filter(Self.isValidKey))
    }

    public static func load(from defaults: UserDefaults = .standard) -> PlannedRestDays {
        PlannedRestDays(storage: defaults.string(forKey: storageKey) ?? "")
    }

    /// Text zum Speichern, sortiert.
    public var storage: String {
        keys.sorted().joined(separator: ",")
    }

    public var isEmpty: Bool {
        keys.isEmpty
    }

    public func contains(_ date: Date, calendar: Calendar) -> Bool {
        keys.contains(Self.key(for: date, calendar: calendar))
    }

    /// Ruhetage im Zeitraum `[start, end)`.
    public func count(in interval: DateInterval, calendar: Calendar) -> Int {
        var count = 0
        var day = calendar.startOfDay(for: interval.start)
        while day < interval.end {
            if contains(day, calendar: calendar) { count += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return count
    }

    /// Wochenziel einer Woche: höchstens so viele Trainingstage, wie Tage frei sind. 0 = ganze Woche Ruhe.
    public func weeklyTarget(_ target: Int, week: DateInterval, calendar: Calendar) -> Int {
        let days = max(calendar.dateComponents([.day], from: week.start, to: week.end).day ?? 7, 1)
        let free = max(days - count(in: week, calendar: calendar), 0)
        return min(max(target, 1), free)
    }

    /// Setzt bzw. entfernt einen Ruhetag und verwirft sehr alte Einträge.
    public mutating func set(_ isRestDay: Bool, on date: Date, calendar: Calendar, now: Date = .now) {
        let key = Self.key(for: date, calendar: calendar)
        if isRestDay {
            keys.insert(key)
        } else {
            keys.remove(key)
        }
        if let cutoff = calendar.date(byAdding: .day, value: -Self.keptDays, to: now) {
            let oldest = Self.key(for: cutoff, calendar: calendar)
            keys = keys.filter { $0 >= oldest }
        }
    }

    /// Schlüssel eines Tages im angegebenen Kalender, z. B. „2026-12-24“.
    public static func key(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func isValidKey(_ key: String) -> Bool {
        key.count == 10 && key.split(separator: "-").count == 3
    }
}

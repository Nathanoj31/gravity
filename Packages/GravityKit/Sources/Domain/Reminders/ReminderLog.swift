import Foundation

/// Was heute (und an den letzten Tagen) erledigt wurde, je Erinnerung mit Zeitpunkt.
///
/// Quelle für „heute schon erledigt“: Einträge melden sich über `ReminderActivityLogging`,
/// Creatin und „Handy weg“ werden abgehakt. Die Serie (z. B. „Handstand · Serie 12 Tage“) zählt hieraus.
public struct ReminderLog: Codable, Hashable, Sendable {
    private var entries: [ReminderKind: [Date]]

    /// So weit zurück bleiben Einträge erhalten (für die Serie).
    public static let retentionDays = 120

    public init() {
        entries = [:]
    }

    public mutating func record(_ kind: ReminderKind, at date: Date) {
        entries[kind, default: []].append(date)
        entries[kind]?.sort()
    }

    /// Nimmt das Abhaken eines Tages zurück.
    public mutating func removeEntries(_ kind: ReminderKind, on day: Date, calendar: Calendar) {
        entries[kind]?.removeAll { calendar.isDate($0, inSameDayAs: day) }
    }

    /// Nimmt den letzten Eintrag eines Tages zurück, z. B. wenn ein GtG-Satz wieder gelöscht wird.
    public mutating func removeLast(_ kind: ReminderKind, on day: Date, calendar: Calendar) {
        guard let index = entries[kind]?.lastIndex(where: { calendar.isDate($0, inSameDayAs: day) }) else { return }
        entries[kind]?.remove(at: index)
    }

    public func entries(_ kind: ReminderKind, on day: Date, calendar: Calendar) -> [Date] {
        (entries[kind] ?? []).filter { calendar.isDate($0, inSameDayAs: day) }
    }

    public func isLogged(_ kind: ReminderKind, on day: Date, calendar: Calendar) -> Bool {
        (entries[kind] ?? []).contains { calendar.isDate($0, inSameDayAs: day) }
    }

    /// Tage in Folge mit Eintrag direkt vor `day` (der Tag selbst zählt nicht mit).
    public func streak(_ kind: ReminderKind, before day: Date, calendar: Calendar) -> Int {
        var count = 0
        var current = calendar.startOfDay(for: day)
        while let previous = calendar.date(byAdding: .day, value: -1, to: current), isLogged(kind, on: previous, calendar: calendar) {
            count += 1
            current = previous
        }
        return count
    }

    /// Entfernt alte Einträge, damit UserDefaults klein bleibt.
    public mutating func prune(now: Date, calendar: Calendar) {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.retentionDays, to: calendar.startOfDay(for: now)) else { return }
        for kind in entries.keys {
            entries[kind]?.removeAll { $0 < cutoff }
        }
    }
}

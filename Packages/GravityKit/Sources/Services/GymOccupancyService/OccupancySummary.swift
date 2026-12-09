import Foundation

/// Kennzahlen eines Tages für die Detailseite der Gym-Auslastung (SY-05).
public struct OccupancyDaySummary: Equatable, Sendable {
    /// Die vollste Stunde des Tages.
    public let peak: OccupancySlot?
    /// Durchschnitt aller Stunden in Prozent, gerundet.
    public let average: Int?
    /// Ruhigste Stunden, die noch kommen (bzw. des ganzen Tages, wenn nichts mehr kommt), aufsteigend nach Auslastung.
    public let quietest: [OccupancySlot]

    /// - Parameter limit: Wie viele ruhige Stunden höchstens vorgeschlagen werden.
    public init(slots: [OccupancySlot], limit: Int = 3) {
        peak = slots.max { $0.percentage < $1.percentage }
        average = slots.isEmpty ? nil : Int((Double(slots.reduce(0) { $0 + $1.percentage }) / Double(slots.count)).rounded())
        let upcoming = slots.filter { $0.isFuture || $0.isCurrent }
        let candidates = upcoming.isEmpty ? slots : upcoming
        quietest = Array(
            candidates
                .sorted { ($0.percentage, $0.hour) < ($1.percentage, $1.hour) }
                .prefix(max(limit, 0))
        )
    }
}

public extension GymWeekOccupancy {
    /// Durchschnittliche Auslastung je Wochentag, z. B. für den Wochenüberblick.
    func averages() -> [GymWeekday: Int] {
        days.compactMapValues { OccupancyDaySummary(slots: $0).average }
    }

    /// Höchster Wert der ganzen Woche, als gemeinsamer Maßstab für alle Tage.
    var weekPeak: Int {
        days.values.lazy.flatMap { $0 }.map(\.percentage).max() ?? 0
    }
}

public extension OccupancySlot {
    /// Stunde als Zeitspanne, z. B. `18–19 Uhr`.
    var timeSpan: String {
        "\(hour)–\(hour + 1) Uhr"
    }
}

public extension OccupancySlot {
    /// Einordnung in Worten, unabhängig von der Schreibweise der Website.
    var levelText: String {
        switch percentage {
        case ..<25: "Wenig los"
        case ..<50: "Normal"
        case ..<75: "Gut besucht"
        default: "Voll"
        }
    }
}

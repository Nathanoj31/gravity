import Foundation

/// Eine Nacht Schlaf aus Apple Health: vom ersten bis zum letzten Schlafabschnitt.
public struct SleepNight: Hashable, Sendable {
    /// Einschlafen: Beginn des ersten Schlafabschnitts.
    public var start: Date
    /// Aufwachen: Ende des letzten Schlafabschnitts.
    public var end: Date
    /// Tatsächlich geschlafene Zeit ohne Wachphasen, in Sekunden.
    public var asleep: TimeInterval

    public init(start: Date, end: Date, asleep: TimeInterval) {
        self.start = start
        self.end = end
        self.asleep = asleep
    }

    /// Nickerchen am Tag zählen nicht zur Nacht: Abschnitte, die zwischen 11 und 18 Uhr beginnen.
    static let napHours = 11..<18
    /// Kürzere „Nächte“ sind meist Messfehler oder ein Nickerchen am Abend.
    static let minimumAsleep: TimeInterval = 60 * 60

    /// Fasst Schlafabschnitte zu Nächten zusammen.
    ///
    /// Eine Nacht reicht von Mittag bis Mittag. Überlappende Abschnitte (z. B. Apple Watch und iPhone
    /// gleichzeitig) zählen nur einmal.
    /// - Parameter intervals: Abschnitte, in denen geschlafen wurde (ohne „Im Bett“ und „Wach“).
    /// - Returns: Nächte, älteste zuerst.
    public static func nights(from intervals: [DateInterval], calendar: Calendar = .current) -> [SleepNight] {
        let nightly = intervals.filter { !napHours.contains(calendar.component(.hour, from: $0.start)) }
        let grouped = Dictionary(grouping: nightly) { interval in
            calendar.startOfDay(for: interval.start.addingTimeInterval(-12 * 3_600))
        }
        return grouped.values.compactMap { parts -> SleepNight? in
            let merged = merge(parts)
            guard let first = merged.first, let last = merged.last else { return nil }
            let asleep = merged.reduce(0) { $0 + $1.duration }
            guard asleep >= minimumAsleep else { return nil }
            return SleepNight(start: first.start, end: last.end, asleep: asleep)
        }
        .sorted { $0.end < $1.end }
    }

    /// Aufwachen heute: Ende der Nacht, die heute zwischen 3 und 14 Uhr endet und schon vorbei ist.
    /// `nil`, solange die Uhr noch keine Schlafdaten für die Nacht geliefert hat.
    public static func wakeUp(from intervals: [DateInterval], now: Date, calendar: Calendar = .current) -> Date? {
        nights(from: intervals, calendar: calendar)
            .last { night in
                calendar.isDate(night.end, inSameDayAs: now)
                    && night.end <= now
                    && wakeHours.contains(calendar.component(.hour, from: night.end))
            }?
            .end
    }

    /// Zu diesen Stunden gilt das Ende einer Nacht als Aufwachen am Morgen.
    static let wakeHours = 3..<14

    /// Verschmilzt überlappende Abschnitte, sortiert nach Beginn.
    private static func merge(_ intervals: [DateInterval]) -> [DateInterval] {
        var merged: [DateInterval] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                merged.append(interval)
            }
        }
        return merged
    }
}

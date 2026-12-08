import Foundation

/// Echte Pausen eines Trainings aus den Zeitpunkten der Haken (WO-11, WO-20).
///
/// Der Pausentimer zeigt nur die geplante Pause. Wie lange wirklich pausiert wurde, steckt in den
/// Abstand zwischen zwei Haken. Davon geht die geschätzte Dauer des Satzes ab (`secondsPerRep` je Wdh.),
/// bis die Apple Watch den Satz selbst messen kann.
public struct RestStatistics: Hashable, Sendable {
    /// Ein abgehakter Satz: Zeitpunkt und Wdh. (für die geschätzte Satzdauer).
    public struct Completion: Hashable, Sendable {
        public let date: Date
        public let reps: Int?

        public init(date: Date, reps: Int?) {
            self.date = date
            self.reps = reps
        }
    }

    /// Geschätzte Dauer einer Wiederholung in Sekunden.
    public static let secondsPerRep: TimeInterval = 3
    /// Kürzere Abstände sind Doppeltipps oder nachträglich abgehakte Sätze.
    public static let minimumGap: TimeInterval = 10
    /// Längere Abstände sind Unterbrechungen (Gerät gesucht, Gespräch, Cardio), keine Satzpause.
    public static let maximumGap: TimeInterval = 15 * 60

    /// Durchschnittliche echte Pause in Sekunden.
    public let averageSeconds: TimeInterval
    /// Längste echte Pause in Sekunden.
    public let longestSeconds: TimeInterval
    /// Anzahl gemessener Pausen.
    public let count: Int

    /// `nil`, wenn es keine messbare Pause gibt (z. B. nachgetragenes Training).
    public init?(completions: [Completion]) {
        let sorted = completions.sorted { $0.date < $1.date }
        let rests: [TimeInterval] = zip(sorted, sorted.dropFirst()).compactMap { previous, next in
            let gap = next.date.timeIntervalSince(previous.date)
            guard gap >= Self.minimumGap, gap <= Self.maximumGap else { return nil }
            let setDuration = Double(next.reps ?? 0) * Self.secondsPerRep
            return max(gap - setDuration, 0)
        }
        guard !rests.isEmpty else { return nil }
        averageSeconds = rests.reduce(0, +) / Double(rests.count)
        longestSeconds = rests.max() ?? 0
        count = rests.count
    }
}

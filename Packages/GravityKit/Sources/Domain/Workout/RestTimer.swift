import Foundation

/// Pausentimer, der nur Start- und Endzeitpunkt speichert (WO-11, architecture.md Abschnitt 4).
///
/// Weil kein Zähler tickt, stimmt die Restzeit auch nach Hintergrund, Neustart oder Absturz.
public struct RestTimer: Hashable, Codable, Sendable {
    public static let adjustmentStep: TimeInterval = 15

    public let startedAt: Date
    public private(set) var endsAt: Date

    public init(startedAt: Date, duration: TimeInterval) {
        self.startedAt = startedAt
        self.endsAt = startedAt.addingTimeInterval(max(duration, 0))
    }

    public var duration: TimeInterval {
        endsAt.timeIntervalSince(startedAt)
    }

    public func remaining(at date: Date) -> TimeInterval {
        max(endsAt.timeIntervalSince(date), 0)
    }

    public func isFinished(at date: Date) -> Bool {
        date >= endsAt
    }

    /// Anteil der verstrichenen Pause, 0 bis 1.
    public func progress(at date: Date) -> Double {
        guard duration > 0 else { return 1 }
        return min(max(date.timeIntervalSince(startedAt) / duration, 0), 1)
    }

    /// Verlängert oder verkürzt die Pause (±15 s, WO-12). Endet nie vor `now`.
    public func adjusted(by seconds: TimeInterval, now: Date) -> Self {
        var copy = self
        copy.endsAt = max(endsAt.addingTimeInterval(seconds), now)
        return copy
    }
}

/// Startwerte für die Pausenlänge, bis die ProgressionEngine smarte Pausen liefert (WO-12, M2/M3).
public struct RestPolicy: Hashable, Sendable {
    public var defaultSeconds: Int
    public var warmupSeconds: Int

    public init(defaultSeconds: Int = 120, warmupSeconds: Int = 60) {
        self.defaultSeconds = defaultSeconds
        self.warmupSeconds = warmupSeconds
    }

    /// Pausenlänge nach einem abgehakten Satz oder `nil` für keine Pause.
    ///
    /// - Parameter continuesSuperset: Im Supersatz folgt direkt die nächste Übung, daher keine Pause.
    public func restSeconds(after type: SetType, exerciseDefault: Int?, continuesSuperset: Bool) -> Int? {
        if continuesSuperset { return nil }
        if type == .warmup { return warmupSeconds }
        return exerciseDefault ?? defaultSeconds
    }
}

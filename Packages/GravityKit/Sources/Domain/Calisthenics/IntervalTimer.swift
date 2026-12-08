import Foundation

/// Intervall-Modus für Zirkel (CA-10).
public enum IntervalMode: String, CaseIterable, Codable, Sendable {
    /// Every Minute On the Minute: zu Beginn jedes Intervalls eine feste Zahl Wdh., Rest ist Pause.
    case emom
    /// As Many Rounds As Possible: so viele Runden wie möglich in der Gesamtzeit.
    case amrap

    public var displayName: String {
        switch self {
        case .emom: "EMOM"
        case .amrap: "AMRAP"
        }
    }

    public var explanation: String {
        switch self {
        case .emom: "Zu Beginn jedes Intervalls deine Wdh., der Rest ist Pause."
        case .amrap: "So viele Runden wie möglich, bis die Zeit um ist."
        }
    }
}

/// Einstellungen eines Intervall-Timers (CA-10).
public struct IntervalTimerConfig: Hashable, Codable, Sendable {
    public var mode: IntervalMode
    /// Gesamtdauer in Minuten.
    public var minutes: Int
    /// Länge eines EMOM-Intervalls in Sekunden (meist 60).
    public var intervalSeconds: Int

    public init(mode: IntervalMode = .emom, minutes: Int = 10, intervalSeconds: Int = 60) {
        self.mode = mode
        self.minutes = minutes
        self.intervalSeconds = intervalSeconds
    }

    public var totalSeconds: Double {
        Double(minutes * 60)
    }

    /// Zahl der EMOM-Intervalle; AMRAP hat ein einziges.
    public var intervalCount: Int {
        guard mode == .emom, intervalSeconds > 0 else { return 1 }
        return max(Int((totalSeconds / Double(intervalSeconds)).rounded(.up)), 1)
    }

    /// Stand nach `elapsed` Sekunden.
    public func status(elapsed: Double) -> IntervalTimerStatus {
        let clamped = min(max(elapsed, 0), totalSeconds)
        let isFinished = elapsed >= totalSeconds
        switch mode {
        case .amrap:
            let remaining = totalSeconds - clamped
            return IntervalTimerStatus(interval: 1, remainingInInterval: remaining, remainingTotal: remaining, isFinished: isFinished)
        case .emom:
            let length = Double(max(intervalSeconds, 1))
            let index = min(Int(clamped / length), intervalCount - 1)
            let end = min(Double(index + 1) * length, totalSeconds)
            return IntervalTimerStatus(
                interval: index + 1,
                remainingInInterval: end - clamped,
                remainingTotal: totalSeconds - clamped,
                isFinished: isFinished
            )
        }
    }

    /// Kurzer Text fürs Training, z. B. „EMOM 10 × 1:00“ oder „AMRAP 12 min: 7 Runden“.
    public func summary(rounds: Int?, completedSeconds: Double) -> String {
        switch mode {
        case .emom:
            let done = min(Int(completedSeconds / Double(max(intervalSeconds, 1))), intervalCount)
            let length = intervalSeconds % 60 == 0 ? "\(intervalSeconds / 60) min" : "\(intervalSeconds) s"
            return "EMOM \(done) × \(length)"
        case .amrap:
            let minutes = Int((completedSeconds / 60).rounded())
            let roundText = rounds.map { $0 == 1 ? "1 Runde" : "\($0) Runden" } ?? "– Runden"
            return "AMRAP \(minutes) min: \(roundText)"
        }
    }
}

/// Stand eines laufenden Intervall-Timers.
public struct IntervalTimerStatus: Hashable, Sendable {
    /// Aktuelles Intervall ab 1 (bei AMRAP immer 1).
    public let interval: Int
    public let remainingInInterval: Double
    public let remainingTotal: Double
    public let isFinished: Bool
}

import Domain
import Foundation

/// Wie eine Übung im Vergleich zum letzten Mal lief (Session-Score, AN-08).
public enum ExerciseProgress: String, Hashable, Sendable {
    /// Mehr Gewicht, mehr Wdh. oder länger gehalten.
    case better
    /// Etwa wie beim letzten Mal.
    case same
    /// Spürbar schwächer als beim letzten Mal.
    case worse
    /// Erstes Mal mit dieser Übung: Es gibt nichts zu vergleichen, die Basis ist gesetzt.
    case new
}

/// Vergleicht eine Übung mit ihrer letzten Einheit.
///
/// Zwei Werte je Einheit:
/// - **Spitze**: bester sauberer Satz. Mit Gewicht das geschätzte 1RM (mehr Gewicht oder mehr Wdh. heben es),
///   bei Halte-Übungen die längste Haltezeit, sonst die meisten Wdh. in einem Satz.
/// - **Menge**: Volumen, ohne Gewicht die Summe der Wdh. bzw. Haltezeit.
///
/// Besser ist, wenn die Spitze steigt, oder wenn sie hält und die Menge steigt.
/// Schwächer ist, wenn die Spitze sinkt und die Menge das nicht ausgleicht.
/// Kleine Unterschiede (Rundung, umgerechnete Geräte) gelten als gleich.
public struct ExerciseProgressComparer: Sendable {
    public var oneRepMax: OneRepMax
    /// Spielraum der Spitze, als Anteil (1 %).
    public var topTolerance: Double
    /// Spielraum der Menge, als Anteil (2 %).
    public var amountTolerance: Double

    public init(oneRepMax: OneRepMax = OneRepMax(), topTolerance: Double = 0.01, amountTolerance: Double = 0.02) {
        self.oneRepMax = oneRepMax
        self.topTolerance = topTolerance
        self.amountTolerance = amountTolerance
    }

    public func progress(of session: ExerciseSession, previous: ExerciseSession?) -> ExerciseProgress {
        guard let previous else { return .new }
        let current = performance(of: session)
        let before = performance(of: previous)
        guard before.top != nil || before.amount != nil else { return .new }

        let top = Self.ratio(current.top, before.top)
        let amount = Self.ratio(current.amount, before.amount)
        if let top, top > 1 + topTolerance { return .better }
        let topHeld = top.map { $0 >= 1 - topTolerance } ?? true
        let amountRose = amount.map { $0 > 1 + amountTolerance } ?? false
        if topHeld, amountRose { return .better }
        let topDropped = top.map { $0 < 1 - topTolerance } ?? false
        let amountDropped = amount.map { $0 < 1 - amountTolerance } ?? false
        if topDropped, !amountRose { return .worse }
        if top == nil, amountDropped { return .worse }
        return .same
    }

    struct Performance {
        /// Spitze mit Art, damit nur Gleiches verglichen wird.
        var top: Measure?
        var amount: Measure?
    }

    enum Kind { case load, hold, reps }

    struct Measure {
        var kind: Kind
        var value: Double
    }

    func performance(of session: ExerciseSession) -> Performance {
        var bestLoad: Double?
        var longestHold: Double?
        var mostReps: Int?
        for set in session.recordSets {
            if let reps = set.values.reps, reps > 0 {
                mostReps = max(mostReps ?? 0, reps)
                if let weight = session.normalizedWeight(of: set), let estimate = oneRepMax.estimate(weight: weight, reps: reps) {
                    bestLoad = max(bestLoad ?? 0, estimate)
                }
            }
            if set.kind == .duration, let seconds = set.values.durationSeconds, seconds > 0 {
                longestHold = max(longestHold ?? 0, seconds)
            }
        }
        let top: Measure? = if let bestLoad {
            Measure(kind: .load, value: bestLoad)
        } else if let longestHold {
            Measure(kind: .hold, value: longestHold)
        } else if let mostReps {
            Measure(kind: .reps, value: Double(mostReps))
        } else {
            nil
        }

        let counted = session.countedSets
        let volume = session.volume
        let reps = counted.reduce(0) { $0 + ($1.values.reps ?? 0) }
        let seconds = counted.reduce(0) { $0 + ($1.kind == .duration ? $1.values.durationSeconds ?? 0 : 0) }
        let amount: Measure? = if volume > 0 {
            Measure(kind: .load, value: volume)
        } else if seconds > 0 {
            Measure(kind: .hold, value: seconds)
        } else if reps > 0 {
            Measure(kind: .reps, value: Double(reps))
        } else {
            nil
        }
        return Performance(top: top, amount: amount)
    }

    private static func ratio(_ current: Measure?, _ previous: Measure?) -> Double? {
        guard let current, let previous, current.kind == previous.kind, previous.value > 0 else { return nil }
        return current.value / previous.value
    }
}

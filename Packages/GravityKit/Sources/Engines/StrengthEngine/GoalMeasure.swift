import Domain
import Foundation

/// Liest aus einem Training den Wert, der für ein Ziel zählt (AN-17).
///
/// Es zählen nur saubere Arbeitssätze (`recordSets`, CA-08) und keine Sätze mit Band oder fremder Hilfe.
/// Gewichtsziele werden über Epley auf die Ziel-Wdh. umgerechnet: 90 kg × 5 zählt für „100 kg × 1“ als
/// 105 kg geschätzt, erreicht ist das Ziel aber erst, wenn wirklich 100 kg für eine Wdh. abgehakt sind.
public struct GoalMeasure: Sendable {
    public var oneRepMax: OneRepMax

    public init(oneRepMax: OneRepMax = OneRepMax()) {
        self.oneRepMax = oneRepMax
    }

    /// Bester Wert dieses Trainings für das Ziel, `nil` ohne passenden Satz.
    public func value(in session: ExerciseSession, metric: GoalMetric) -> Double? {
        let sets = eligibleSets(in: session, metric: metric)
        switch metric {
        case .load(let targetReps):
            return sets.compactMap { set in estimatedLoad(of: set, in: session, forReps: targetReps) }.max()
        case .reps:
            return sets.compactMap { $0.values.reps.map(Double.init) }.max()
        case .hold:
            return sets.compactMap(\.values.durationSeconds).max()
        }
    }

    /// Ob in diesem Training ein Satz das Ziel wirklich erfüllt (nicht nur geschätzt).
    public func isAchieved(in session: ExerciseSession, metric: GoalMetric, target: Double) -> Bool {
        let tolerance = 0.001
        return eligibleSets(in: session, metric: metric).contains { set in
            switch metric {
            case .load(let targetReps):
                guard let reps = set.values.reps, reps >= targetReps, let load = load(of: set, in: session) else { return false }
                return load + tolerance >= target
            case .reps:
                return Double(set.values.reps ?? 0) + tolerance >= target
            case .hold:
                return (set.values.durationSeconds ?? 0) + tolerance >= target
            }
        }
    }

    // MARK: Hilfen

    private func eligibleSets(in session: ExerciseSession, metric: GoalMetric) -> [LoggedSet] {
        session.recordSets.filter { set in
            guard set.technique.band == nil else { return false }
            if set.kind != .assistedBodyweight, (set.values.assistWeight ?? 0) > 0 { return false }
            if case .load = metric, set.kind == .weightedBodyweight, set.values.addedWeight == nil { return false }
            return true
        }
    }

    /// Das Gewicht, in dem das Ziel formuliert ist: Hantelgewicht (auf die Referenz-Variante umgerechnet)
    /// bzw. Zusatzgewicht.
    private func load(of set: LoggedSet, in session: ExerciseSession) -> Double? {
        switch set.kind {
        case .weightReps: session.normalizedWeight(of: set)
        case .weightedBodyweight: set.values.addedWeight
        default: nil
        }
    }

    /// Geschätztes Gewicht für `targetReps` Wdh. Gerechnet wird mit der Gesamtlast (bei Zusatzgewicht inkl. Körpergewicht),
    /// danach zurück auf das Gewicht des Ziels.
    private func estimatedLoad(of set: LoggedSet, in session: ExerciseSession, forReps targetReps: Int) -> Double? {
        guard let reps = set.values.reps, let load = load(of: set, in: session) else { return nil }
        if reps == targetReps { return load }
        let total = set.kind == .weightReps ? load : (session.normalizedWeight(of: set) ?? load)
        let offset = total - load
        guard let estimate = oneRepMax.estimate(weight: total, reps: reps) else { return nil }
        return oneRepMax.weight(forReps: targetReps, oneRepMax: estimate) - offset
    }
}

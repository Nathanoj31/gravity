import Domain
import StrengthEngine

/// Kalibrierung für neue Übungen oder Geräte (requirements.md 4.6).
///
/// Nach jedem Test-Satz (Ziel 8–10 Wdh.) gibt Jonathan den RIR an. Aus Wdh. + RIR wird das 1RM
/// geschätzt und das Gewicht für die Zielzone vorgeschlagen, bis RIR 2–3 erreicht ist.
public struct Calibration: Sendable {
    public var targetReps: ClosedRange<Int>
    public var targetRIR: ClosedRange<Int>
    public var oneRepMax: OneRepMax

    public init(targetReps: ClosedRange<Int> = 8...10, targetRIR: ClosedRange<Int> = 2...3, oneRepMax: OneRepMax = OneRepMax(maxReps: 20)) {
        self.targetReps = targetReps
        self.targetRIR = targetRIR
        self.oneRepMax = oneRepMax
    }

    public enum Step: Hashable, Sendable {
        /// Weiteren Test-Satz mit diesem Gewicht machen.
        case tryWeight(Double)
        /// Kalibrierung fertig; das Gewicht wird Startgewicht.
        case done(startWeight: Double)
    }

    /// Nächster Schritt nach einem Test-Satz.
    public func next(after set: WorkingSetResult, weightStep: Double) -> Step {
        let rir = set.rir ?? targetRIR.lowerBound
        if targetReps.contains(set.reps), targetRIR.contains(rir) {
            return .done(startWeight: set.weight)
        }
        let possibleReps = set.reps + rir
        guard let estimate = oneRepMax.estimate(weight: set.weight, reps: max(possibleReps, 1)) else {
            // Sehr viele Wdh.: deutlich steigern.
            return .tryWeight(WeightRounding.round(set.weight * 1.25 + weightStep, step: weightStep))
        }
        let goalReps = midpoint(targetReps) + midpoint(targetRIR)
        let suggested = WeightRounding.round(oneRepMax.weight(forReps: goalReps, oneRepMax: estimate), step: weightStep)
        // Immer mindestens einen Schritt bewegen, sonst hängt die Kalibrierung.
        if suggested == set.weight {
            return .tryWeight(rir > targetRIR.upperBound ? set.weight + weightStep : max(set.weight - weightStep, weightStep))
        }
        return .tryWeight(suggested)
    }

    /// Startgewicht aus einer bekannten Variante derselben Übung (EX-06).
    public func startWeight(
        knownWeight: Double,
        known: VariantConversion,
        target: VariantConversion,
        weightStep: Double
    ) -> Double {
        WeightRounding.round(target.denormalized(known.normalized(knownWeight)), step: weightStep)
    }

    private func midpoint(_ range: ClosedRange<Int>) -> Int {
        (range.lowerBound + range.upperBound) / 2
    }
}

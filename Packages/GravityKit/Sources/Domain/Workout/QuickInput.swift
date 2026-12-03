// Bausteine der schnellen Eingabe (WO-04). Stepper und Scroll-Rad stecken im DesignSystem (`MetricKind`).

/// Vorschlag, der die Werte eines Satzes mit einem Tipp füllt (WO-04, WO-06).
public struct SetSuggestion: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case lastTime
        case previousSet
        case addWeight(Double)
        case addRep
    }

    public let kind: Kind
    public let values: SetValues

    public init(kind: Kind, values: SetValues) {
        self.kind = kind
        self.values = values
    }
}

public enum QuickInputSuggestions {
    /// Vorschläge für einen offenen Satz.
    ///
    /// - Parameters:
    ///   - current: bereits eingetragene Werte des Satzes.
    ///   - previousSet: Werte des vorherigen Satzes in diesem Training (gleiche Seite).
    ///   - lastTime: Werte desselben Satzes beim letzten Mal (gleiches Gerät, WO-06).
    ///   - weightStep: Gerätschritt in kg (EX-07).
    public static func make(
        kind: ExerciseKind,
        current: SetValues,
        previousSet: SetValues?,
        lastTime: SetValues?,
        weightStep: Double
    ) -> [SetSuggestion] {
        var result: [SetSuggestion] = []
        if let lastTime, !lastTime.isEmpty(for: kind), lastTime != current {
            result.append(SetSuggestion(kind: .lastTime, values: lastTime))
        }
        if let previousSet, !previousSet.isEmpty(for: kind), previousSet != current, previousSet != lastTime {
            result.append(SetSuggestion(kind: .previousSet, values: previousSet))
        }
        guard kind != .cardio, kind != .duration else { return result }

        let base = current.isEmpty(for: kind) ? (previousSet ?? lastTime ?? current) : current
        if let increased = increasedWeight(base, kind: kind, step: weightStep) {
            result.append(SetSuggestion(kind: .addWeight(weightStep), values: increased))
        }
        if let reps = base.reps {
            var values = base
            values.reps = reps + 1
            result.append(SetSuggestion(kind: .addRep, values: values))
        }
        return result
    }

    private static func increasedWeight(_ values: SetValues, kind: ExerciseKind, step: Double) -> SetValues? {
        var result = values
        switch kind {
        case .weightReps:
            guard let weight = values.weight else { return nil }
            result.weight = weight + step
        case .weightedBodyweight:
            result.addedWeight = (values.addedWeight ?? 0) + step
        case .assistedBodyweight:
            guard let assist = values.assistWeight, assist > 0 else { return nil }
            result.assistWeight = max(assist - step, 0)
        case .bodyweight, .duration, .cardio:
            return nil
        }
        return result
    }
}

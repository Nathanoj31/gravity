// Bausteine der schnellen Eingabe (WO-04). Stepper und Ziffernfeld stecken im DesignSystem (`MetricKind`).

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
    ///   - allowsFinerSteps: ob kleinere Schritte als der Gerätschritt möglich sind (z. B. Zusatzscheiben).
    ///     Bei Kurz- und Kettlebells gibt es nur die festen Gewichte, dort `false`.
    ///   - placeholder: grau angezeigte Werte, die Abhaken übernimmt (z. B. das Tagesziel).
    ///   - availableWeights: Gewichte des Geräts. Mit fester Liste ist „+ Gewicht“ immer die nächste echte Stufe.
    public static func make(
        kind: ExerciseKind,
        current: SetValues,
        previousSet: SetValues?,
        lastTime: SetValues?,
        weightStep: Double,
        allowsFinerSteps: Bool = true,
        placeholder: SetValues? = nil,
        availableWeights: AvailableWeights? = nil
    ) -> [SetSuggestion] {
        var result: [SetSuggestion] = []
        // Was beim Abhaken ohnehin eingetragen würde, braucht keinen eigenen Chip.
        let shown = current.isEmpty(for: kind) ? placeholder : current
        if let lastTime, !lastTime.isEmpty(for: kind), lastTime != current, lastTime != shown {
            result.append(SetSuggestion(kind: .lastTime, values: lastTime))
        }
        if let previousSet, !previousSet.isEmpty(for: kind), previousSet != current, previousSet != lastTime, previousSet != shown {
            result.append(SetSuggestion(kind: .previousSet, values: previousSet))
        }
        guard kind != .cardio, kind != .duration else { return result }

        let base = current.isEmpty(for: kind) ? (placeholder ?? previousSet ?? lastTime ?? current) : current
        if let availableWeights, availableWeights.isFixed {
            if let stage = nextStage(base, kind: kind, weights: availableWeights) {
                result.append(SetSuggestion(kind: .addWeight(stage.delta), values: stage.values))
            }
        } else {
            let step = WeightIncrement.suggested(for: base.loadForIncrement(kind: kind), deviceStep: weightStep, allowsFinerSteps: allowsFinerSteps)
            if let increased = increasedWeight(base, kind: kind, step: step) {
                result.append(SetSuggestion(kind: .addWeight(step), values: increased))
            }
        }
        if let reps = base.reps {
            var values = base
            values.reps = reps + 1
            result.append(SetSuggestion(kind: .addRep, values: values))
        }
        return result
    }

    /// Nächste echte Stufe des Geräts und der Abstand dorthin. Bei Unterstützung heißt „schwerer“ weniger Hilfe.
    private static func nextStage(_ values: SetValues, kind: ExerciseKind, weights: AvailableWeights) -> (values: SetValues, delta: Double)? {
        var result = values
        switch kind {
        case .weightReps:
            guard let weight = values.weight, let next = weights.next(after: weight) else { return nil }
            result.weight = next
            return (result, next - weight)
        case .weightedBodyweight:
            let added = values.addedWeight ?? 0
            guard let next = weights.next(after: added) else { return nil }
            result.addedWeight = next
            return (result, next - added)
        case .assistedBodyweight:
            guard let assist = values.assistWeight, assist > 0 else { return nil }
            let lower = weights.previous(before: assist) ?? 0
            result.assistWeight = lower
            return (result, assist - lower)
        case .bodyweight, .duration, .cardio:
            return nil
        }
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

/// Schritt für „+ Gewicht“: höchstens der Gerätschritt und bei leichten Gewichten etwa 10 %,
/// damit z. B. 5 kg nicht mit einem Tipp auf 10 kg springen.
public enum WeightIncrement {
    /// Übliche kleine Schritte in kg, aufsteigend.
    static let finerSteps: [Double] = [1.25, 2.5, 5]
    /// Größter Anteil am aktuellen Gewicht, den ein Schritt ausmachen soll.
    static let maximumShare = 0.1

    public static func suggested(for weight: Double?, deviceStep: Double, allowsFinerSteps: Bool = true) -> Double {
        guard allowsFinerSteps, let weight, weight > 0, deviceStep > 0 else { return deviceStep }
        let limit = weight * maximumShare
        guard deviceStep > limit else { return deviceStep }
        let fitting = finerSteps.last { $0 <= limit && $0 < deviceStep }
        return fitting ?? min(finerSteps[0], deviceStep)
    }
}

private extension SetValues {
    /// Das Gewicht, auf das sich ein Schritt bezieht. Bei Bodyweight-Varianten trägt das Körpergewicht
    /// den Großteil der Last, dort bleibt es beim Gerätschritt (`nil`).
    func loadForIncrement(kind: ExerciseKind) -> Double? {
        switch kind {
        case .weightReps: weight
        case .weightedBodyweight, .assistedBodyweight, .bodyweight, .duration, .cardio: nil
        }
    }
}

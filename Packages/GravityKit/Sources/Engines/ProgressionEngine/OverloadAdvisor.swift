import Domain

/// Ergebnis einer Einheit, auf das der Overload-Vorschlag aufbaut.
public struct WorkingSetResult: Hashable, Sendable {
    public var weight: Double
    public var reps: Int
    public var rir: Int?

    public init(weight: Double, reps: Int, rir: Int? = nil) {
        self.weight = weight
        self.reps = reps
        self.rir = rir
    }
}

/// Vorschlag für die nächste Einheit (requirements.md 4.2, doppelte Progression mit RIR).
public enum OverloadSuggestion: Hashable, Sendable {
    /// Gewicht um einen Schritt erhöhen, Wdh. zurück auf das untere Ende.
    case increaseWeight(weight: Double, reps: Int)
    /// Gleiches Gewicht, in mindestens einem Satz eine Wdh. mehr.
    case addRep(weight: Double, reps: Int)
    /// Gewicht halten.
    case hold(weight: Double, reps: Int)
    /// Nach wiederholtem Verfehlen einen Schritt zurück.
    case decreaseWeight(weight: Double, reps: Int)

    public var weight: Double {
        switch self {
        case .increaseWeight(let weight, _), .addRep(let weight, _), .hold(let weight, _), .decreaseWeight(let weight, _):
            weight
        }
    }

    public var reps: Int {
        switch self {
        case .increaseWeight(_, let reps), .addRep(_, let reps), .hold(_, let reps), .decreaseWeight(_, let reps):
            reps
        }
    }

    /// Ob der Vorschlag ein anderes Gewicht als beim letzten Mal bedeutet (rauf oder runter).
    public var changesWeight: Bool {
        switch self {
        case .increaseWeight, .decreaseWeight: true
        case .addRep, .hold: false
        }
    }
}

/// Doppelte Progression mit RIR (requirements.md 4.2). Grundlage ist die letzte Einheit auf demselben Gerät.
public struct OverloadAdvisor: Sendable {
    /// Nach so vielen verfehlten Einheiten in Folge wird das Gewicht reduziert.
    public var missesBeforeDecrease: Int

    public init(missesBeforeDecrease: Int = 2) {
        self.missesBeforeDecrease = missesBeforeDecrease
    }

    /// - Parameters:
    ///   - sessions: Arbeitssätze der letzten Einheiten auf demselben Gerät, neueste zuerst.
    ///   - targetRIR: Ziel-RIR; der untere Wert eines Bereichs wie „1–2“.
    public func suggest(
        sessions: [[WorkingSetResult]],
        repRange: RepRange,
        targetRIR: Int?,
        weightStep: Double
    ) -> OverloadSuggestion? {
        guard let last = sessions.first, !last.isEmpty else { return nil }
        let weight = last.map(\.weight).max() ?? 0
        let topSets = last.filter { $0.weight == weight }

        switch outcome(of: topSets, repRange: repRange, targetRIR: targetRIR) {
        case .topOfRange:
            return .increaseWeight(weight: weight + weightStep, reps: repRange.lower)
        case .inRange:
            let lowest = topSets.map(\.reps).min() ?? repRange.lower
            return .addRep(weight: weight, reps: min(lowest + 1, repRange.upper))
        case .missed:
            let misses = sessions.prefix(missesBeforeDecrease).prefix { session in
                let top = session.map(\.weight).max() ?? 0
                let sets = session.filter { $0.weight == top }
                return top == weight && outcome(of: sets, repRange: repRange, targetRIR: targetRIR) == .missed
            }
            if misses.count >= missesBeforeDecrease, weight - weightStep > 0 {
                return .decreaseWeight(weight: weight - weightStep, reps: repRange.lower)
            }
            return .hold(weight: weight, reps: repRange.lower)
        }
    }

    enum Outcome {
        case topOfRange
        case inRange
        case missed
    }

    func outcome(of sets: [WorkingSetResult], repRange: RepRange, targetRIR: Int?) -> Outcome {
        guard !sets.isEmpty else { return .missed }
        let belowRange = sets.contains { $0.reps < repRange.lower }
        // RIR 0 mit Wdh.-Abfall gegenüber dem ersten Satz gilt als verfehlt.
        let firstReps = sets.first?.reps ?? 0
        let grindedOut = sets.contains { $0.rir == 0 && $0.reps < firstReps }
        if belowRange || grindedOut { return .missed }

        let allAtTop = sets.allSatisfy { $0.reps >= repRange.upper }
        let rirOK = targetRIR.map { target in sets.allSatisfy { ($0.rir ?? target) >= target } } ?? true
        return allAtTop && rirOK ? .topOfRange : .inRange
    }
}

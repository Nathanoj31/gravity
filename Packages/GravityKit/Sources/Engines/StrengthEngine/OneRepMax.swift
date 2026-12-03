import Domain

/// Geschätztes Ein-Wiederholungs-Maximum nach Epley (requirements.md 4.1, AN-02).
public struct OneRepMax: Hashable, Sendable {
    /// Sätze mit mehr Wdh. sind für eine Schätzung zu ungenau.
    public var maxReps: Int

    public init(maxReps: Int = 12) {
        self.maxReps = maxReps
    }

    /// `1RM = Gewicht × (1 + Wdh. / 30)`, bei 1 Wdh. gilt das Gewicht selbst.
    public func estimate(weight: Double, reps: Int) -> Double? {
        guard weight > 0, (1...maxReps).contains(reps) else { return nil }
        if reps == 1 { return weight }
        return weight * (1 + Double(reps) / 30)
    }

    /// Umkehrung: Gewicht, das bei gegebenem 1RM für `reps` Wdh. möglich ist.
    public func weight(forReps reps: Int, oneRepMax: Double) -> Double {
        guard reps > 1 else { return oneRepMax }
        return oneRepMax / (1 + Double(reps) / 30)
    }

    /// Bestes geschätztes 1RM einer Einheit (normiert, nur zählende Sätze).
    public func best(in session: ExerciseSession) -> Double? {
        session.countedSets.compactMap { set in
            guard let reps = set.values.reps, let weight = session.normalizedWeight(of: set) else { return nil }
            return estimate(weight: weight, reps: reps)
        }
        .max()
    }
}

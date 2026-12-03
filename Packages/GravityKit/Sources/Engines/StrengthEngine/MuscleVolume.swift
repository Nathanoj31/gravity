import Domain

/// Arbeitssätze und Volumen je Muskelgruppe (AN-04).
public struct MuscleLoad: Hashable, Sendable {
    /// Gewichtete Satzzahl: primär 1, sekundär 0,5.
    public var sets: Double = 0
    /// Gewichtetes Volumen in kg.
    public var volume: Double = 0

    public init(sets: Double = 0, volume: Double = 0) {
        self.sets = sets
        self.volume = volume
    }
}

/// Verteilt Sätze auf Muskelgruppen: primäre Muskeln voll, sekundäre halb (AN-04).
public struct MuscleVolumeCalculator: Sendable {
    public var primaryShare: Double
    public var secondaryShare: Double

    public init(primaryShare: Double = 1, secondaryShare: Double = 0.5) {
        self.primaryShare = primaryShare
        self.secondaryShare = secondaryShare
    }

    public func share(of role: MuscleRole) -> Double {
        switch role {
        case .primary: primaryShare
        case .secondary: secondaryShare
        }
    }

    /// - Parameter sessions: Einheiten mit den Muskeln der jeweiligen Übung.
    public func load(of sessions: [(session: ExerciseSession, muscles: [MuscleGroup: MuscleRole])]) -> [MuscleGroup: MuscleLoad] {
        var result: [MuscleGroup: MuscleLoad] = [:]
        for (session, muscles) in sessions {
            let counted = session.countedSets
            guard !counted.isEmpty else { continue }
            let volume = session.volume
            for (muscle, role) in muscles {
                let share = share(of: role)
                result[muscle, default: MuscleLoad()].sets += Double(counted.count) * share
                result[muscle, default: MuscleLoad()].volume += volume * share
            }
        }
        return result
    }
}

/// Balance zwischen gegensätzlichen Muskelgruppen (AN-04).
public enum MuscleBalance {
    /// Anteil der ersten Gruppe an der Summe (0–1) oder `nil` ohne Sätze.
    public static func ratio(
        _ load: [MuscleGroup: MuscleLoad],
        _ first: Set<MuscleGroup>,
        versus second: Set<MuscleGroup>
    ) -> Double? {
        let firstSets = first.reduce(0) { $0 + (load[$1]?.sets ?? 0) }
        let secondSets = second.reduce(0) { $0 + (load[$1]?.sets ?? 0) }
        let total = firstSets + secondSets
        guard total > 0 else { return nil }
        return firstSets / total
    }
}

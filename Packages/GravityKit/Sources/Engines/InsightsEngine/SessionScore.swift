/// Session-Score 0–100 (requirements.md 4.7, AN-08).
///
/// Bestandteile, jeweils 0–1: Volumen gegenüber dem Schnitt der letzten 4 gleichen Trainingstage,
/// erfüllte Plan-Sätze, erreichte Bestleistungen und Overload-Ziele, Regelmäßigkeit in der Woche.
/// Fehlt ein Bestandteil (z. B. freies Training ohne Plan), wird sein Gewicht auf die übrigen verteilt.
public struct SessionScore: Sendable {
    public struct Weights: Hashable, Sendable {
        public var volume: Double
        public var plannedSets: Double
        public var achievements: Double
        public var consistency: Double

        public init(volume: Double = 0.4, plannedSets: Double = 0.25, achievements: Double = 0.25, consistency: Double = 0.1) {
            self.volume = volume
            self.plannedSets = plannedSets
            self.achievements = achievements
            self.consistency = consistency
        }
    }

    public struct Input: Hashable, Sendable {
        public var volume: Double
        /// Volumen der letzten bis zu 4 gleichen Trainingstage.
        public var previousVolumes: [Double]
        public var plannedSets: Int?
        public var completedPlannedSets: Int?
        public var personalRecords: Int
        public var overloadTargets: Int
        public var overloadTargetsHit: Int
        public var workoutsThisWeek: Int
        public var weeklyTarget: Int

        public init(
            volume: Double,
            previousVolumes: [Double] = [],
            plannedSets: Int? = nil,
            completedPlannedSets: Int? = nil,
            personalRecords: Int = 0,
            overloadTargets: Int = 0,
            overloadTargetsHit: Int = 0,
            workoutsThisWeek: Int = 1,
            weeklyTarget: Int = 3
        ) {
            self.volume = volume
            self.previousVolumes = previousVolumes
            self.plannedSets = plannedSets
            self.completedPlannedSets = completedPlannedSets
            self.personalRecords = personalRecords
            self.overloadTargets = overloadTargets
            self.overloadTargetsHit = overloadTargetsHit
            self.workoutsThisWeek = workoutsThisWeek
            self.weeklyTarget = weeklyTarget
        }
    }

    public var weights: Weights

    public init(weights: Weights = Weights()) {
        self.weights = weights
    }

    public func score(_ input: Input) -> Int {
        let parts: [(weight: Double, value: Double?)] = [
            (weights.volume, volumePart(input)),
            (weights.plannedSets, plannedPart(input)),
            (weights.achievements, achievementPart(input)),
            (weights.consistency, consistencyPart(input)),
        ]
        let available = parts.compactMap { part in part.value.map { (part.weight, $0) } }
        let totalWeight = available.reduce(0) { $0 + $1.0 }
        guard totalWeight > 0 else { return 0 }
        let score = available.reduce(0) { $0 + $1.0 * $1.1 } / totalWeight
        return Int((score * 100).rounded())
    }

    /// 100 % des Durchschnitts ergibt 0,8; 125 % und mehr ergeben 1.
    func volumePart(_ input: Input) -> Double? {
        let previous = input.previousVolumes.suffix(4)
        guard !previous.isEmpty else { return nil }
        let average = previous.reduce(0, +) / Double(previous.count)
        guard average > 0 else { return nil }
        return min(input.volume / average * 0.8, 1)
    }

    func plannedPart(_ input: Input) -> Double? {
        guard let planned = input.plannedSets, planned > 0 else { return nil }
        return min(Double(input.completedPlannedSets ?? 0) / Double(planned), 1)
    }

    /// Jede Bestleistung zählt wie ein erreichtes Overload-Ziel; ohne Ziele reicht eine Bestleistung für die Hälfte.
    func achievementPart(_ input: Input) -> Double {
        if input.overloadTargets > 0 {
            let hit = Double(input.overloadTargetsHit + input.personalRecords)
            return min(hit / Double(input.overloadTargets), 1)
        }
        return min(Double(input.personalRecords) * 0.5, 1)
    }

    func consistencyPart(_ input: Input) -> Double {
        min(Double(input.workoutsThisWeek) / Double(max(input.weeklyTarget, 1)), 1)
    }
}

import Foundation
import StrengthEngine

/// Session-Score 0–100 (requirements.md 4.7, AN-08).
///
/// Bestandteile, jeweils 0–1:
/// - **Fortschritt je Übung** (50 %): jede Übung gegen ihr letztes Mal. Besser 1, gleich 0,8, schwächer 0,6.
///   Eine neue Übung zählt wie „gleich“, damit das erste Training nicht bestraft wird. Bestleistungen stecken
///   automatisch im „besser“.
/// - **Plan-Sätze** (35 %): geschaffte Arbeitssätze des Plan-Tags.
/// - **Konstanz im Soll** (15 %): Trainingstage dieser Woche gegen das, was nach dem Wochentag fällig ist.
///   Montag mit einem Training ist voll im Soll.
///
/// Fehlt ein Bestandteil (z. B. freies Training ohne Plan), wird sein Gewicht auf die übrigen verteilt.
public struct SessionScore: Sendable {
    public struct Weights: Hashable, Sendable {
        public var progress: Double
        public var plannedSets: Double
        public var consistency: Double

        public init(progress: Double = 0.5, plannedSets: Double = 0.35, consistency: Double = 0.15) {
            self.progress = progress
            self.plannedSets = plannedSets
            self.consistency = consistency
        }
    }

    public struct Input: Hashable, Sendable {
        /// Je Übung, wie sie im Vergleich zum letzten Mal lief.
        public var exerciseProgress: [ExerciseProgress]
        public var plannedSets: Int?
        public var completedPlannedSets: Int?
        /// Trainingstage dieser Woche bis einschließlich heute.
        public var trainingDaysThisWeek: Int
        /// Tag der Woche, 1 = Montag … 7 = Sonntag.
        public var dayOfWeek: Int
        public var weeklyTarget: Int

        public init(
            exerciseProgress: [ExerciseProgress] = [],
            plannedSets: Int? = nil,
            completedPlannedSets: Int? = nil,
            trainingDaysThisWeek: Int = 1,
            dayOfWeek: Int = 1,
            weeklyTarget: Int = 3
        ) {
            self.exerciseProgress = exerciseProgress
            self.plannedSets = plannedSets
            self.completedPlannedSets = completedPlannedSets
            self.trainingDaysThisWeek = trainingDaysThisWeek
            self.dayOfWeek = dayOfWeek
            self.weeklyTarget = weeklyTarget
        }
    }

    public var weights: Weights

    public init(weights: Weights = Weights()) {
        self.weights = weights
    }

    public func score(_ input: Input) -> Int {
        let parts: [(weight: Double, value: Double?)] = [
            (weights.progress, progressPart(input)),
            (weights.plannedSets, plannedPart(input)),
            (weights.consistency, consistencyPart(input)),
        ]
        let available = parts.compactMap { part in part.value.map { (part.weight, $0) } }
        let totalWeight = available.reduce(0) { $0 + $1.0 }
        guard totalWeight > 0 else { return 0 }
        let score = available.reduce(0) { $0 + $1.0 * $1.1 } / totalWeight
        return Int((score * 100).rounded())
    }

    /// Punkte einer Übung im Vergleich zum letzten Mal.
    public static func points(for progress: ExerciseProgress) -> Double {
        switch progress {
        case .better: 1
        case .same, .new: 0.8
        case .worse: 0.6
        }
    }

    func progressPart(_ input: Input) -> Double? {
        guard !input.exerciseProgress.isEmpty else { return nil }
        let total = input.exerciseProgress.reduce(0) { $0 + Self.points(for: $1) }
        return total / Double(input.exerciseProgress.count)
    }

    func plannedPart(_ input: Input) -> Double? {
        guard let planned = input.plannedSets, planned > 0 else { return nil }
        return min(Double(input.completedPlannedSets ?? 0) / Double(planned), 1)
    }

    /// Fällig sind bis zum heutigen Wochentag `Wochenziel × Tag / 7` Trainingstage, mindestens einer.
    func consistencyPart(_ input: Input) -> Double {
        let day = min(max(input.dayOfWeek, 1), 7)
        let due = max(Double(max(input.weeklyTarget, 1)) * Double(day) / 7, 1)
        return min(Double(input.trainingDaysThisWeek) / due, 1)
    }
}

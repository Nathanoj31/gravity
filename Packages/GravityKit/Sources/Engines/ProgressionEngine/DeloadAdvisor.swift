import Foundation

/// Grund für einen Deload-Hinweis (requirements.md 4.4, AN-13).
public enum DeloadReason: Hashable, Sendable {
    /// Geschätztes 1RM stagniert oder sinkt bei mehreren Hauptübungen.
    case stagnatingStrength(exerciseCount: Int)
    /// RIR liegt über eine Woche deutlich unter dem Ziel.
    case lowRIR(averageBelowTarget: Double)
    /// Der Mesozyklus erreicht seine geplante Deload-Woche.
    case plannedDeloadWeek

    public var message: String {
        switch self {
        case .stagnatingStrength(let count):
            "Dein geschätztes 1RM stagniert bei \(count) Hauptübungen seit drei Einheiten."
        case .lowRIR:
            "Deine Sätze waren diese Woche deutlich härter als geplant."
        case .plannedDeloadWeek:
            "Laut Mesozyklus steht jetzt eine Deload-Woche an."
        }
    }
}

/// Prüft, ob ein Deload sinnvoll ist. Ein Hinweis ist nur ein Vorschlag (requirements.md 4.4).
public struct DeloadAdvisor: Sendable {
    /// So viele Einheiten ohne Fortschritt zählen als Stagnation.
    public var stagnationSessions: Int
    /// Ab so vielen stagnierenden Hauptübungen erscheint der Hinweis.
    public var minimumStagnatingExercises: Int
    /// So viele RIR-Punkte unter dem Ziel im Schnitt gelten als „deutlich“.
    public var rirTolerance: Double
    /// Mindestzahl Sätze mit RIR in der Woche, damit der Schnitt aussagekräftig ist.
    public var minimumRIRSets: Int

    public init(
        stagnationSessions: Int = 3,
        minimumStagnatingExercises: Int = 2,
        rirTolerance: Double = 1,
        minimumRIRSets: Int = 6
    ) {
        self.stagnationSessions = stagnationSessions
        self.minimumStagnatingExercises = minimumStagnatingExercises
        self.rirTolerance = rirTolerance
        self.minimumRIRSets = minimumRIRSets
    }

    /// - Parameters:
    ///   - oneRepMaxHistory: je Hauptübung das beste 1RM pro Einheit, älteste zuerst.
    ///   - weeklyRIR: RIR-Werte der letzten 7 Tage mit dem jeweiligen Ziel-RIR.
    ///   - isPlannedDeloadWeek: Mesozyklus-Woche ist als Deload markiert.
    public func reasons(
        oneRepMaxHistory: [[Double]],
        weeklyRIR: [(rir: Int, target: Int)],
        isPlannedDeloadWeek: Bool
    ) -> [DeloadReason] {
        var reasons: [DeloadReason] = []
        if isPlannedDeloadWeek {
            reasons.append(.plannedDeloadWeek)
        }
        let stagnating = oneRepMaxHistory.filter(isStagnating).count
        if stagnating >= minimumStagnatingExercises {
            reasons.append(.stagnatingStrength(exerciseCount: stagnating))
        }
        if weeklyRIR.count >= minimumRIRSets {
            let gap = weeklyRIR.reduce(0.0) { $0 + Double($1.target - $1.rir) } / Double(weeklyRIR.count)
            if gap >= rirTolerance {
                reasons.append(.lowRIR(averageBelowTarget: gap))
            }
        }
        return reasons
    }

    /// Die letzten `stagnationSessions` Einheiten liegen nicht über dem Bestwert davor.
    func isStagnating(_ history: [Double]) -> Bool {
        guard history.count > stagnationSessions else { return false }
        let recent = history.suffix(stagnationSessions)
        let before = history.dropLast(stagnationSessions).max() ?? 0
        return (recent.max() ?? 0) <= before
    }
}

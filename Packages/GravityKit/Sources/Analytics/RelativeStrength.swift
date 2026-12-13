import Domain
import Foundation
import InsightsEngine
import StrengthEngine

/// Kraft-Level (AN-19) und relative Kraft (AN-21) einer Übung.
///
/// Relative Kraft = geschätztes 1RM (bei Körpergewichtsübungen die Gesamtlast, CA-03) geteilt durch das
/// Körpergewicht am Tag der Einheit. Das Körpergewicht kommt aus dem Satz selbst, sonst aus dem letzten
/// Messwert davor, sonst aus dem ersten danach.
public struct RelativeStrength: Sendable {
    /// Verhältnis je Einheit, älteste zuerst.
    public let series: [DatedValue]
    /// Grundübung mit Kraftstandard, falls die Übung eine ist.
    public let lift: StrengthLift?
    /// Bestes 1RM der letzten 90 Tage, bezogen auf das aktuelle Körpergewicht.
    public let rating: StrengthRating?
    public let currentBodyWeight: Double?

    public var latest: Double? {
        series.last?.value
    }

    /// Veränderung des Verhältnisses über die Reihe; `nil` unter zwei Werten.
    public var change: Double? {
        guard let first = series.first?.value, let last = series.last?.value, series.count >= 2 else { return nil }
        return last - first
    }
}

@MainActor
public extension ExerciseHistory {
    /// - Parameters:
    ///   - exerciseName: Name der Übung, um die Grundübung zu erkennen.
    ///   - bodyWeights: Körpergewicht-Messwerte, älteste zuerst.
    func relativeStrength(exerciseName: String, bodyWeights: [DatedValue], now: Date = .now) -> RelativeStrength {
        let rule = OneRepMax()
        let sorted = bodyWeights.sorted { $0.date < $1.date }
        var series: [DatedValue] = []
        var recentBest: Double?
        for session in sessions {
            guard let oneRepMax = rule.best(in: session) else { continue }
            if now.timeIntervalSince(session.date) <= 90 * 86_400 {
                recentBest = max(recentBest ?? 0, oneRepMax)
            }
            let fromSet = session.countedSets.lazy.compactMap(\.bodyweight).first
            guard let bodyWeight = fromSet ?? Self.bodyWeight(on: session.date, in: sorted), bodyWeight > 0 else { continue }
            series.append(DatedValue(date: session.date, value: oneRepMax / bodyWeight))
        }
        let current = sorted.last?.value ?? sessions.last?.countedSets.lazy.compactMap(\.bodyweight).first
        let lift = StrengthLift.matching(name: exerciseName)
        let rating = lift.flatMap { lift in
            recentBest.flatMap { best in current.flatMap { lift.rating(oneRepMax: best, bodyWeight: $0) } }
        }
        return RelativeStrength(series: series, lift: lift, rating: rating, currentBodyWeight: current)
    }

    private static func bodyWeight(on date: Date, in sorted: [DatedValue]) -> Double? {
        sorted.last { $0.date <= date }?.value ?? sorted.first?.value
    }
}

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
    /// Bei Körpergewichtsübungen: saubere Wdh. ohne Zusatz, die für die nächste Stufe reichen; `nil` sonst.
    public let repsForNextLevel: Int?
    /// Beste Wdh. eines Satzes ohne Zusatz und Hilfe in den letzten 90 Tagen (Körpergewichtsübungen).
    public let bestBodyweightReps: Int?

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
    /// Körpergewichtsübungen: bis zu so vielen Wdh. fließen in die 1RM-Schätzung ein. Wer 20 Klimmzüge schafft,
    /// soll dafür im Kraft-Level auch Punkte bekommen, nicht nur für Sätze mit Zusatzgewicht (Jonathan, 17.12.2026).
    static let bodyweightMaxReps = 30

    /// - Parameters:
    ///   - exerciseName: Name der Übung, um die Grundübung zu erkennen.
    ///   - bodyWeights: Körpergewicht-Messwerte, älteste zuerst.
    func relativeStrength(exerciseName: String, bodyWeights: [DatedValue], now: Date = .now) -> RelativeStrength {
        let sorted = bodyWeights.sorted { $0.date < $1.date }
        var series: [DatedValue] = []
        var recentBest: Double?
        var recentReps: Int?
        for session in sessions {
            let measured = Self.bodyWeight(on: session.date, in: sorted)
            guard let oneRepMax = Self.bestOneRepMax(in: session, fallbackBodyWeight: measured) else { continue }
            if now.timeIntervalSince(session.date) <= 90 * 86_400 {
                recentBest = max(recentBest ?? 0, oneRepMax)
                if let reps = Self.bestBodyweightReps(in: session) {
                    recentReps = max(recentReps ?? 0, reps)
                }
            }
            let fromSet = session.countedSets.lazy.compactMap(\.bodyweight).first
            guard let bodyWeight = fromSet ?? measured, bodyWeight > 0 else { continue }
            series.append(DatedValue(date: session.date, value: oneRepMax / bodyWeight))
        }
        let current = sorted.last?.value ?? sessions.last?.countedSets.lazy.compactMap(\.bodyweight).first
        let lift = StrengthLift.matching(name: exerciseName)
        let rating = lift.flatMap { lift in
            recentBest.flatMap { best in current.flatMap { lift.rating(oneRepMax: best, bodyWeight: $0) } }
        }
        let isBodyweight = sessions.last?.countedSets.first?.kind.usesBodyweight ?? false
        var repsForNext: Int?
        if isBodyweight, let lift, let rating, let next = rating.nextLevel, let current {
            repsForNext = lift.repsAtBodyweight(for: next, bodyWeight: current, maxReps: Self.bodyweightMaxReps)
        }
        return RelativeStrength(
            series: series,
            lift: lift,
            rating: rating,
            currentBodyWeight: current,
            repsForNextLevel: repsForNext,
            bestBodyweightReps: isBodyweight ? recentReps : nil
        )
    }

    /// Bestes geschätztes 1RM einer Einheit. Bei Körpergewichtsübungen ist die Last die Gesamtlast
    /// (KG + Zusatz − Hilfe); fehlt das Körpergewicht am Satz, gilt der Messwert vom Tag. Sätze bis
    /// `bodyweightMaxReps` Wdh. zählen, damit auch hohe Wiederholungszahlen ohne Zusatz ins Level eingehen.
    static func bestOneRepMax(in session: ExerciseSession, fallbackBodyWeight: Double?) -> Double? {
        session.countedSets.compactMap { set -> Double? in
            guard let reps = set.values.reps else { return nil }
            if set.kind.usesBodyweight {
                let load = SetLoad.effectiveWeight(kind: set.kind, values: set.values, bodyweight: set.bodyweight ?? fallbackBodyWeight)
                return load.flatMap { OneRepMax(maxReps: bodyweightMaxReps).estimate(weight: $0, reps: reps) }
            }
            return session.normalizedWeight(of: set).flatMap { OneRepMax().estimate(weight: $0, reps: reps) }
        }
        .max()
    }

    /// Meiste Wdh. in einem Satz ohne Zusatzgewicht und ohne Hilfe.
    static func bestBodyweightReps(in session: ExerciseSession) -> Int? {
        session.countedSets
            .filter { $0.kind.usesBodyweight && ($0.values.addedWeight ?? 0) <= 0 && ($0.values.assistWeight ?? 0) <= 0 }
            .compactMap(\.values.reps)
            .max()
    }

    private static func bodyWeight(on date: Date, in sorted: [DatedValue]) -> Double? {
        sorted.last { $0.date <= date }?.value ?? sorted.first?.value
    }
}

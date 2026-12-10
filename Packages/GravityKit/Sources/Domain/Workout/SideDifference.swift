import Foundation

/// Unterschied zwischen linker und rechter Seite bei einseitigen Übungen (WO-08).
///
/// Verglichen wird, was sich zwischen den Seiten unterscheidet: bei gleichem Gewicht die Wdh. (bzw. Sekunden),
/// bei verschiedenen Gewichten das geschätzte 1RM nach Epley. Für ganze Trainings zählt die Summe je Seite.
public struct SideDifference: Hashable, Sendable {
    public enum Measure: Hashable, Sendable {
        case reps
        case seconds
        /// Geschätztes 1RM in kg, wenn die Gewichte verschieden sind.
        case strength
        /// Gewicht × Wdh. je Seite über ein Training.
        case volume
    }

    public let measure: Measure
    public let left: Double
    public let right: Double

    public init(measure: Measure, left: Double, right: Double) {
        self.measure = measure
        self.left = left
        self.right = right
    }

    /// Die schwächere Seite; `nil`, wenn beide gleich sind.
    public var weakerSide: SetSide? {
        if abs(left - right) < 0.0001 { return nil }
        return left < right ? .left : .right
    }

    /// Absoluter Abstand, z. B. 2 Wdh.
    public var gap: Double {
        abs(left - right)
    }

    /// Abstand in Prozent der stärkeren Seite.
    public var percent: Double {
        let stronger = max(left, right)
        return stronger > 0 ? gap / stronger * 100 : 0
    }

    /// Ab 10 % lohnt ein Hinweis, darunter ist es Tagesform.
    public var isNotable: Bool {
        percent >= 10
    }

    /// Vergleich zweier Satzwerte (links, rechts); `nil`, wenn eine Seite keine Werte hat.
    public static func between(left: SetValues, right: SetValues, kind: ExerciseKind) -> Self? {
        if kind == .duration {
            guard let leftSeconds = left.durationSeconds, let rightSeconds = right.durationSeconds else { return nil }
            return Self(measure: .seconds, left: leftSeconds, right: rightSeconds)
        }
        guard let leftReps = left.reps, let rightReps = right.reps else { return nil }
        let leftLoad = left.load(for: kind) ?? 0
        let rightLoad = right.load(for: kind) ?? 0
        if abs(leftLoad - rightLoad) < 0.001 {
            return Self(measure: .reps, left: Double(leftReps), right: Double(rightReps))
        }
        // Mit unterschiedlicher Unterstützung lassen sich die Seiten ohne Körpergewicht nicht fair vergleichen.
        guard kind != .assistedBodyweight else { return nil }
        return Self(measure: .strength, left: epley(leftLoad, reps: leftReps), right: epley(rightLoad, reps: rightReps))
    }

    /// Summe je Seite über alle gezählten Sätze eines Trainings; `nil` ohne Sätze auf beiden Seiten.
    public static func session(_ sets: [LoggedSet]) -> Self? {
        let counted = sets.filter { $0.countsTowardStatistics && $0.side != .both }
        guard let kind = counted.first?.kind,
              counted.contains(where: { $0.side == .left }),
              counted.contains(where: { $0.side == .right }) else { return nil }
        func total(_ side: SetSide, _ value: (LoggedSet) -> Double?) -> Double {
            counted.filter { $0.side == side }.compactMap(value).reduce(0, +)
        }
        switch kind {
        case .duration:
            let seconds: (LoggedSet) -> Double? = { $0.values.durationSeconds }
            return Self(measure: .seconds, left: total(.left, seconds), right: total(.right, seconds))
        case .weightReps, .weightedBodyweight:
            let volume: (LoggedSet) -> Double? = { set in
                guard let reps = set.values.reps else { return nil }
                return (set.values.load(for: set.kind) ?? 0) * Double(reps)
            }
            let difference = Self(measure: .volume, left: total(.left, volume), right: total(.right, volume))
            // Ohne Gewicht (z. B. Zusatzgewicht leer) bleibt nur der Vergleich der Wdh.
            if difference.left > 0 || difference.right > 0 { return difference }
            fallthrough
        default:
            let reps: (LoggedSet) -> Double? = { $0.values.reps.map(Double.init) }
            return Self(measure: .reps, left: total(.left, reps), right: total(.right, reps))
        }
    }

    private static func epley(_ load: Double, reps: Int) -> Double {
        load * (1 + Double(reps) / 30)
    }
}

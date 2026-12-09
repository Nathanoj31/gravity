/// Unterschied des aktuellen Satzes zum selben Satz beim letzten Mal, z. B. „+2,5 kg“ (WO-31).
///
/// Es zählt nur der wichtigste Wert: erst die Last (Gewicht, Zusatzgewicht bzw. Hilfe), bei gleicher Last
/// die Wiederholungen, bei Zeit-Übungen die Dauer. Gleich wie letztes Mal ergibt `nil`, damit nichts
/// Überflüssiges im Training steht. Cardio wird nicht verglichen.
public enum SetComparison: Hashable, Sendable {
    /// Gewicht bzw. Zusatzgewicht in kg, positiv = mehr.
    case load(Double)
    /// Hilfe (Band, Maschine) in kg, negativ = weniger Hilfe = besser.
    case assist(Double)
    case reps(Int)
    case seconds(Int)

    /// Ab dieser Abweichung gilt eine Last als verändert (Rundung bei lbs/kg).
    static let loadTolerance = 0.01

    public static func make(current: SetValues, last: SetValues?, kind: ExerciseKind) -> SetComparison? {
        guard let last else { return nil }
        switch kind {
        case .weightReps:
            return load(current.weight, last.weight) ?? reps(current.reps, last.reps)
        case .weightedBodyweight:
            return load(current.addedWeight ?? 0, last.addedWeight ?? 0) ?? reps(current.reps, last.reps)
        case .assistedBodyweight:
            if let current = current.assistWeight, let previous = last.assistWeight,
               abs(current - previous) >= loadTolerance {
                return .assist(current - previous)
            }
            return reps(current.reps, last.reps)
        case .bodyweight:
            return reps(current.reps, last.reps)
        case .duration:
            guard let current = current.durationSeconds, let previous = last.durationSeconds else { return nil }
            let delta = Int((current - previous).rounded())
            return delta == 0 ? nil : .seconds(delta)
        case .cardio:
            return nil
        }
    }

    /// Ob der Satz gegenüber dem letzten Mal schwerer bzw. länger ist.
    public var isProgress: Bool {
        switch self {
        case .load(let value): value > 0
        case .assist(let value): value < 0
        case .reps(let value): value > 0
        case .seconds(let value): value > 0
        }
    }

    private static func load(_ current: Double?, _ previous: Double?) -> SetComparison? {
        guard let current, let previous, abs(current - previous) >= loadTolerance else { return nil }
        return .load(current - previous)
    }

    private static func reps(_ current: Int?, _ previous: Int?) -> SetComparison? {
        guard let current, let previous, current != previous else { return nil }
        return .reps(current - previous)
    }
}

/// Last und Volumen eines Satzes (requirements.md, Abschnitt 4.8).
///
/// Bodyweight-Übungen rechnen mit dem beim Satz gespeicherten Körpergewicht (WO-09):
/// `Volumen = (Körpergewicht + Zusatzgewicht − Unterstützung) × Wdh.`
public enum SetLoad {
    /// Bewegte Last in kg oder `nil`, wenn der Typ keine Last hat bzw. Angaben fehlen.
    public static func effectiveWeight(kind: ExerciseKind, values: SetValues, bodyweight: Double?) -> Double? {
        switch kind {
        case .weightReps:
            return values.weight
        case .bodyweight:
            return bodyweight
        case .weightedBodyweight:
            guard let bodyweight else { return nil }
            return bodyweight + (values.addedWeight ?? 0)
        case .assistedBodyweight:
            guard let bodyweight else { return nil }
            return max(bodyweight - (values.assistWeight ?? 0), 0)
        case .duration, .cardio:
            return nil
        }
    }

    /// Volumen in kg (Last × Wdh.) oder `nil`, wenn es nicht berechnet werden kann.
    public static func volume(kind: ExerciseKind, values: SetValues, bodyweight: Double?) -> Double? {
        guard let reps = values.reps,
              let weight = effectiveWeight(kind: kind, values: values, bodyweight: bodyweight) else { return nil }
        return weight * Double(reps)
    }
}

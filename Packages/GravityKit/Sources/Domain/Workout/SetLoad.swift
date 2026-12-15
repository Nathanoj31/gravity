/// Last und Volumen eines Satzes (requirements.md, Abschnitt 4.8).
///
/// Bodyweight-Übungen rechnen mit dem beim Satz gespeicherten Körpergewicht (WO-09, CA-03):
/// `Gesamtlast = Körpergewicht + Zusatzgewicht − Unterstützung`, `Volumen = Gesamtlast × Wdh.`
/// Zusatzgewicht (Weste, Gürtel) und Unterstützung (Band, Maschine) zählen bei allen
/// Körpergewichtsübungen, damit z. B. Liegestütze mit Weste oder Dips mit Band fair vergleichbar bleiben.
public enum SetLoad {
    /// Bewegte Last in kg oder `nil`, wenn der Typ keine Last hat bzw. Angaben fehlen.
    public static func effectiveWeight(kind: ExerciseKind, values: SetValues, bodyweight: Double?) -> Double? {
        switch kind {
        case .weightReps:
            return values.weight
        case .bodyweight, .weightedBodyweight, .assistedBodyweight:
            guard let bodyweight else { return nil }
            return max(bodyweight + (values.addedWeight ?? 0) - (values.assistWeight ?? 0), 0)
        case .duration, .cardio:
            return nil
        }
    }

    /// Volumen in kg (Last × Wdh. × Hanteln) oder `nil`, wenn es nicht berechnet werden kann.
    public static func volume(kind: ExerciseKind, values: SetValues, bodyweight: Double?) -> Double? {
        guard let reps = values.reps,
              let weight = effectiveWeight(kind: kind, values: values, bodyweight: bodyweight) else { return nil }
        return weight * Double(reps) * volumeFactor(kind: kind, values: values)
    }

    /// Faktor fürs Volumen: Kurzhanteln „je Hand“ zählen doppelt (2 × 20 kg = 40 kg), sonst 1.
    public static func volumeFactor(kind: ExerciseKind, values: SetValues) -> Double {
        guard kind == .weightReps, let count = values.implementCount else { return 1 }
        return Double(min(max(count, 1), 2))
    }
}

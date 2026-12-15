import Domain
import Foundation
import Persistence

/// Kurzhantel-Gewicht „je Hand“ oder „gesamt“ (Ideenliste 15.12.2026, Variante 3A).
///
/// Bei Übungen mit zwei Hanteln (Kurzhantel, Kettlebell, nicht einarmig) merkt sich Gravity je Übung, ob das
/// eingetragene Gewicht je Hand gilt. Abgehakte Sätze bekommen dann `implementCount = 2`, und das Volumen
/// zählt 2 × 20 kg als 40 kg. Gewicht, Vorschläge und Bestwerte bleiben beim eingetragenen Wert.
public enum PerHandWeight {
    static let storageKey = "workout.perHandWeight"

    /// Gespeicherte Wahl je Übung; ohne Eintrag „je Hand“.
    public static func isPerHand(exerciseID: UUID, defaults: UserDefaults = .standard) -> Bool {
        (defaults.dictionary(forKey: storageKey)?[exerciseID.uuidString] as? Bool) ?? true
    }

    public static func setPerHand(_ isPerHand: Bool, exerciseID: UUID, defaults: UserDefaults = .standard) {
        var stored = defaults.dictionary(forKey: storageKey) ?? [:]
        stored[exerciseID.uuidString] = isPerHand
        defaults.set(stored, forKey: storageKey)
    }
}

public extension WorkoutEditor {
    /// Ob die Übung mit zwei Hanteln gemacht wird und den Schalter „je Hand / gesamt“ hat.
    func supportsPerHandWeight(_ entry: WorkoutExercise) -> Bool {
        guard let exercise = entry.exercise, exercise.kind == .weightReps, !exercise.isUnilateral else { return false }
        let equipment = entry.variant?.equipment ?? exercise.equipment
        return equipment == .dumbbell || equipment == .kettlebell
    }

    /// Aktuelle Wahl der Übung; `false` bei Übungen ohne Schalter.
    func isWeightPerHand(_ entry: WorkoutExercise) -> Bool {
        _ = perHandRevision
        guard supportsPerHandWeight(entry), let id = entry.exercise?.id else { return false }
        return PerHandWeight.isPerHand(exerciseID: id)
    }

    /// Stellt um und passt die schon abgehakten Sätze dieser Übung im laufenden Training an.
    func setWeightPerHand(_ isPerHand: Bool, for entry: WorkoutExercise) {
        guard supportsPerHandWeight(entry), let id = entry.exercise?.id else { return }
        PerHandWeight.setPerHand(isPerHand, exerciseID: id)
        perHandRevision += 1
        perform {
            for set in entry.sets ?? [] where set.isCompleted {
                set.implementCount = isPerHand ? 2 : nil
            }
            try workouts.save()
        }
    }

    /// Beim Abhaken: Anzahl Hanteln nach der Wahl der Übung festhalten.
    internal func stampImplementCount(on set: SetEntry, in entry: WorkoutExercise) {
        guard supportsPerHandWeight(entry) else { return }
        set.implementCount = isWeightPerHand(entry) ? 2 : nil
    }
}

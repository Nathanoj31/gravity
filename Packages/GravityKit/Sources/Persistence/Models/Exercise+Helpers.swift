import Domain
import Foundation

public extension Exercise {
    func muscles(_ role: MuscleRole) -> Set<MuscleGroup> {
        Set((muscleTargets ?? []).filter { $0.role == role }.compactMap(\.muscle))
    }

    /// Körperregion des Hauptmuskels, z. B. für die Farbe des Vorschaubilds.
    var primaryRegion: BodyRegion? {
        muscles(.primary).min { $0.rawValue < $1.rawValue }?.region
    }

    /// Aktuelle Werte als Entwurf zum Bearbeiten.
    var draft: ExerciseDraft {
        ExerciseDraft(
            name: name,
            kind: kind,
            equipment: equipment,
            isUnilateral: isUnilateral,
            primaryMuscles: muscles(.primary),
            secondaryMuscles: muscles(.secondary),
            restSeconds: defaultRestSeconds
        )
    }

    /// Nicht archivierte Geräte-Varianten, alphabetisch.
    var activeVariants: [ExerciseVariant] {
        (variants ?? []).filter { !$0.isArchived }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Notizen, die beim Training angezeigt werden (EX-08): allgemeine und die des gewählten Geräts.
    func notes(for variant: ExerciseVariant?) -> [ExerciseNote] {
        (notes ?? [])
            .filter { $0.variant == nil || $0.variant?.id == variant?.id }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Gewichtsschritt für Stepper und Vorschläge (EX-07).
    func weightStep(for variant: ExerciseVariant?) -> Double {
        variant?.weightStep ?? equipment.defaultWeightStep
    }
}

public extension ExerciseVariant {
    var draft: VariantDraft {
        VariantDraft(
            name: name,
            equipment: equipment,
            weightStep: weightStep,
            barWeight: barWeight,
            isPlateLoaded: isPlateLoaded
        )
    }
}

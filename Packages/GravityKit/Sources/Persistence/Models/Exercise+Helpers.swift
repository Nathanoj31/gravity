import Domain
import Foundation

public extension Exercise {
    func muscles(_ role: MuscleRole) -> Set<MuscleGroup> {
        Set((muscleTargets ?? []).filter { $0.role == role }.compactMap(\.muscle))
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

    /// Geräte-Einstellungen wie Sitz oder Lehne (EX-12): die des gewählten Geräts, ohne Gerät die der Übung.
    func machineSettings(for variant: ExerciseVariant?) -> MachineSettings {
        guard let variant else { return MachineSettings(storage: machineSettingsRaw) }
        return MachineSettings(storage: variant.machineSettingsRaw)
    }

    /// Speichert die Geräte-Einstellungen am gewählten Gerät bzw. ohne Gerät an der Übung.
    func setMachineSettings(_ settings: MachineSettings, for variant: ExerciseVariant?) {
        if let variant {
            variant.machineSettingsRaw = settings.storageString
        } else {
            machineSettingsRaw = settings.storageString
        }
    }

    /// Gewichtsschritt für Stepper und Vorschläge (EX-07).
    func weightStep(for variant: ExerciseVariant?) -> Double {
        variant?.weightStep ?? equipment.defaultWeightStep
    }

    /// Gewichte, die es für diese Übung auf dem Gerät gibt (EX-07).
    ///
    /// Mit Gerät gelten dessen Angaben. Ohne Gerät: Langhantel = Stange plus Scheiben,
    /// plate-loaded = Scheiben, sonst der übliche Schritt des Equipments.
    /// - Parameters:
    ///   - plates: verfügbare Scheiben (Gewicht, Paare) aus den Einstellungen.
    ///   - barWeight: Gewicht der Langhantelstange aus den Einstellungen.
    func availableWeights(for variant: ExerciseVariant?, plates: [(weight: Double, pairs: Int)], barWeight: Double) -> AvailableWeights {
        if let variant {
            return variant.draft.availableWeights(plates: plates)
        }
        switch equipment {
        case .barbell: return .plates(base: barWeight, plates: plates)
        case .plateLoaded: return .plates(base: 0, plates: plates)
        default: return .continuous(step: equipment.defaultWeightStep)
        }
    }
}

public extension ExerciseVariant {
    var draft: VariantDraft {
        VariantDraft(
            name: name,
            equipment: equipment,
            weightStep: weightStep,
            barWeight: barWeight,
            isPlateLoaded: isPlateLoaded,
            minimumWeight: minimumWeight,
            maximumWeight: maximumWeight,
            addOnWeight: addOnWeight,
            customWeights: AvailableWeights.parseList(customWeightsRaw ?? ""),
            machineSettings: MachineSettings(storage: machineSettingsRaw)
        )
    }
}

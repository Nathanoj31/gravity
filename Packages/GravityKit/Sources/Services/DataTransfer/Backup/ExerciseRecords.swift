import Foundation
import Persistence

// Backup-Datensätze für Übungen. Jeder Datensatz spiegelt ein SwiftData-Modell 1:1;
// Beziehungen stehen als UUID darin. Neue Felder kommen immer als Optional dazu,
// damit ältere Backups lesbar bleiben.

struct ExerciseRecord: Codable, Sendable, Equatable {
    var id: UUID
    var name: String
    var kind: String
    var equipment: String
    var isUnilateral: Bool
    var isFavorite: Bool
    var isArchived: Bool
    var isBuiltIn: Bool
    var defaultRestSeconds: Int?
    var repRangeLower: Int?
    var repRangeUpper: Int?
    var targetRIR: Int?
    /// Geräte-Einstellungen (Sitz, Lehne …), seit Schema V3; fehlen in älteren Backups.
    var machineSettings: String?
    /// Skill-Stufe, seit Schema V4; fehlt in älteren Backups.
    var skillStage: String?
    var createdAt: Date

    init(_ model: Exercise) {
        id = model.id
        name = model.name
        kind = model.kindRaw
        equipment = model.equipmentRaw
        isUnilateral = model.isUnilateral
        isFavorite = model.isFavorite
        isArchived = model.isArchived
        isBuiltIn = model.isBuiltIn
        defaultRestSeconds = model.defaultRestSeconds
        repRangeLower = model.repRangeLower
        repRangeUpper = model.repRangeUpper
        targetRIR = model.targetRIR
        machineSettings = model.machineSettingsRaw
        skillStage = model.skillStageRaw
        createdAt = model.createdAt
    }

    func makeModel() -> Exercise {
        let model = Exercise(name: name)
        model.id = id
        model.kindRaw = kind
        model.equipmentRaw = equipment
        model.isUnilateral = isUnilateral
        model.isFavorite = isFavorite
        model.isArchived = isArchived
        model.isBuiltIn = isBuiltIn
        model.defaultRestSeconds = defaultRestSeconds
        model.repRangeLower = repRangeLower
        model.repRangeUpper = repRangeUpper
        model.targetRIR = targetRIR
        model.machineSettingsRaw = machineSettings
        model.skillStageRaw = skillStage
        model.createdAt = createdAt
        return model
    }
}

struct ExerciseVariantRecord: Codable, Sendable, Equatable {
    var id: UUID
    var exerciseID: UUID?
    var name: String
    var equipment: String
    var weightStep: Double
    var barWeight: Double?
    var isPlateLoaded: Bool
    /// Geräte-Gewichte, seit Schema V2; fehlen in älteren Backups.
    var minimumWeight: Double?
    var maximumWeight: Double?
    var addOnWeight: Double?
    var customWeights: String?
    /// Geräte-Einstellungen (Sitz, Lehne …), seit Schema V3.
    var machineSettings: String?
    var conversionFactor: Double
    var conversionOffset: Double
    var isArchived: Bool
    var createdAt: Date

    init(_ model: ExerciseVariant) {
        id = model.id
        exerciseID = model.exercise?.id
        name = model.name
        equipment = model.equipmentRaw
        weightStep = model.weightStep
        barWeight = model.barWeight
        isPlateLoaded = model.isPlateLoaded
        minimumWeight = model.minimumWeight
        maximumWeight = model.maximumWeight
        addOnWeight = model.addOnWeight
        customWeights = model.customWeightsRaw
        machineSettings = model.machineSettingsRaw
        conversionFactor = model.conversionFactor
        conversionOffset = model.conversionOffset
        isArchived = model.isArchived
        createdAt = model.createdAt
    }

    func makeModel() -> ExerciseVariant {
        let model = ExerciseVariant(name: name, weightStep: weightStep)
        model.id = id
        model.equipmentRaw = equipment
        model.barWeight = barWeight
        model.isPlateLoaded = isPlateLoaded
        model.minimumWeight = minimumWeight
        model.maximumWeight = maximumWeight
        model.addOnWeight = addOnWeight
        model.customWeightsRaw = customWeights
        model.machineSettingsRaw = machineSettings
        model.conversionFactor = conversionFactor
        model.conversionOffset = conversionOffset
        model.isArchived = isArchived
        model.createdAt = createdAt
        return model
    }
}

struct MuscleTargetRecord: Codable, Sendable, Equatable {
    var id: UUID
    var exerciseID: UUID?
    var muscle: String
    var role: String

    init(_ model: MuscleTarget) {
        id = model.id
        exerciseID = model.exercise?.id
        muscle = model.muscleRaw
        role = model.roleRaw
    }

    func makeModel() -> MuscleTarget {
        let model = MuscleTarget(muscle: .chest, role: .primary)
        model.id = id
        model.muscleRaw = muscle
        model.roleRaw = role
        return model
    }
}

struct ExerciseNoteRecord: Codable, Sendable, Equatable {
    var id: UUID
    var exerciseID: UUID?
    var variantID: UUID?
    var text: String
    var createdAt: Date
    var updatedAt: Date

    init(_ model: ExerciseNote) {
        id = model.id
        exerciseID = model.exercise?.id
        variantID = model.variant?.id
        text = model.text
        createdAt = model.createdAt
        updatedAt = model.updatedAt
    }

    func makeModel() -> ExerciseNote {
        let model = ExerciseNote(text: text)
        model.id = id
        model.createdAt = createdAt
        model.updatedAt = updatedAt
        return model
    }
}

struct ExerciseAlternativeRecord: Codable, Sendable, Equatable {
    var id: UUID
    var exerciseID: UUID?
    var alternativeID: UUID?
    var order: Int

    init(_ model: ExerciseAlternative) {
        id = model.id
        exerciseID = model.exercise?.id
        alternativeID = model.alternative?.id
        order = model.order
    }

    func makeModel() -> ExerciseAlternative {
        let model = ExerciseAlternative(order: order)
        model.id = id
        return model
    }
}

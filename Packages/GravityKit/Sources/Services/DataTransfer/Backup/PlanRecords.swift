import Foundation
import Persistence

// Backup-Datensätze für Pläne, Mesozyklen und Vorlagen.

struct PlanRecord: Codable, Sendable, Equatable {
    var id: UUID
    var name: String
    var isArchived: Bool
    var createdAt: Date
    var lastUsedAt: Date?

    init(_ model: Plan) {
        id = model.id
        name = model.name
        isArchived = model.isArchived
        createdAt = model.createdAt
        lastUsedAt = model.lastUsedAt
    }

    func makeModel() -> Plan {
        let model = Plan(name: name)
        model.id = id
        model.isArchived = isArchived
        model.createdAt = createdAt
        model.lastUsedAt = lastUsedAt
        return model
    }
}

struct PlanDayRecord: Codable, Sendable, Equatable {
    var id: UUID
    var planID: UUID?
    var name: String
    var order: Int
    /// Feste Wochentage (Schema V6); fehlt in älteren Sicherungen.
    var weekdays: String?

    init(_ model: PlanDay) {
        id = model.id
        planID = model.plan?.id
        name = model.name
        order = model.order
        weekdays = model.weekdaysRaw
    }

    func makeModel() -> PlanDay {
        let model = PlanDay(name: name, order: order)
        model.id = id
        model.weekdaysRaw = weekdays
        return model
    }
}

struct PlanExerciseRecord: Codable, Sendable, Equatable {
    var id: UUID
    var planDayID: UUID?
    var templateID: UUID?
    var exerciseID: UUID?
    var variantID: UUID?
    var order: Int
    var supersetGroup: Int?
    var restSeconds: Int?
    var repRangeLower: Int?
    var repRangeUpper: Int?
    var targetRIR: Int?

    init(_ model: PlanExercise) {
        id = model.id
        planDayID = model.planDay?.id
        templateID = model.template?.id
        exerciseID = model.exercise?.id
        variantID = model.variant?.id
        order = model.order
        supersetGroup = model.supersetGroup
        restSeconds = model.restSeconds
        repRangeLower = model.repRangeLower
        repRangeUpper = model.repRangeUpper
        targetRIR = model.targetRIR
    }

    func makeModel() -> PlanExercise {
        let model = PlanExercise(order: order)
        model.id = id
        model.supersetGroup = supersetGroup
        model.restSeconds = restSeconds
        model.repRangeLower = repRangeLower
        model.repRangeUpper = repRangeUpper
        model.targetRIR = targetRIR
        return model
    }
}

struct PlannedSetRecord: Codable, Sendable, Equatable {
    var id: UUID
    var planExerciseID: UUID?
    var order: Int
    var type: String
    var targetReps: Int?
    var targetWeight: Double?

    init(_ model: PlannedSet) {
        id = model.id
        planExerciseID = model.planExercise?.id
        order = model.order
        type = model.typeRaw
        targetReps = model.targetReps
        targetWeight = model.targetWeight
    }

    func makeModel() -> PlannedSet {
        let model = PlannedSet(order: order)
        model.id = id
        model.typeRaw = type
        model.targetReps = targetReps
        model.targetWeight = targetWeight
        return model
    }
}

struct MesocycleRecord: Codable, Sendable, Equatable {
    var id: UUID
    var name: String
    var startDate: Date
    var weeklyIncreasePercent: Double?
    var isArchived: Bool

    init(_ model: Mesocycle) {
        id = model.id
        name = model.name
        startDate = model.startDate
        weeklyIncreasePercent = model.weeklyIncreasePercent
        isArchived = model.isArchived
    }

    func makeModel() -> Mesocycle {
        let model = Mesocycle(name: name, startDate: startDate)
        model.id = id
        model.weeklyIncreasePercent = weeklyIncreasePercent
        model.isArchived = isArchived
        return model
    }
}

struct MesocycleWeekRecord: Codable, Sendable, Equatable {
    var id: UUID
    var mesocycleID: UUID?
    var planID: UUID?
    var index: Int
    var isDeload: Bool

    init(_ model: MesocycleWeek) {
        id = model.id
        mesocycleID = model.mesocycle?.id
        planID = model.plan?.id
        index = model.index
        isDeload = model.isDeload
    }

    func makeModel() -> MesocycleWeek {
        let model = MesocycleWeek(index: index, isDeload: isDeload)
        model.id = id
        return model
    }
}

struct WorkoutTemplateRecord: Codable, Sendable, Equatable {
    var id: UUID
    var name: String
    var createdAt: Date
    var lastUsedAt: Date?

    init(_ model: WorkoutTemplate) {
        id = model.id
        name = model.name
        createdAt = model.createdAt
        lastUsedAt = model.lastUsedAt
    }

    func makeModel() -> WorkoutTemplate {
        let model = WorkoutTemplate(name: name)
        model.id = id
        model.createdAt = createdAt
        model.lastUsedAt = lastUsedAt
        return model
    }
}

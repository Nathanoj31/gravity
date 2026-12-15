import Foundation
import Persistence

// Backup-Datensätze für Trainings und Sätze.

struct WorkoutRecord: Codable, Sendable, Equatable {
    var id: UUID
    var planDayID: UUID?
    var title: String?
    var startedAt: Date
    var endedAt: Date?
    var source: String
    var lockerNumber: String?
    var notes: String?
    var partnerName: String?
    var healthKitID: String?
    /// Angelegte Weste/Gürtel, seit Schema V4; fehlt in älteren Backups.
    var wornLoad: String?
    /// Trainingsart und Zuhause-Vorlage, seit Schema V5; fehlen in älteren Backups.
    var trainingKind: String?
    var routineID: String?

    init(_ model: Workout) {
        id = model.id
        planDayID = model.planDay?.id
        title = model.title
        startedAt = model.startedAt
        endedAt = model.endedAt
        source = model.sourceRaw
        lockerNumber = model.lockerNumber
        notes = model.notes
        partnerName = model.partnerName
        healthKitID = model.healthKitID
        wornLoad = model.wornLoadRaw
        trainingKind = model.trainingKindRaw
        routineID = model.routineID
    }

    func makeModel() -> Workout {
        let model = Workout(startedAt: startedAt)
        model.id = id
        model.title = title
        model.endedAt = endedAt
        model.sourceRaw = source
        model.lockerNumber = lockerNumber
        model.notes = notes
        model.partnerName = partnerName
        model.healthKitID = healthKitID
        model.wornLoadRaw = wornLoad
        model.trainingKindRaw = trainingKind
        model.routineID = routineID
        return model
    }
}

struct WorkoutExerciseRecord: Codable, Sendable, Equatable {
    var id: UUID
    var workoutID: UUID?
    var exerciseID: UUID?
    var variantID: UUID?
    var order: Int
    var supersetGroup: Int?
    var skippedBecauseBusy: Bool

    init(_ model: WorkoutExercise) {
        id = model.id
        workoutID = model.workout?.id
        exerciseID = model.exercise?.id
        variantID = model.variant?.id
        order = model.order
        supersetGroup = model.supersetGroup
        skippedBecauseBusy = model.skippedBecauseBusy
    }

    func makeModel() -> WorkoutExercise {
        let model = WorkoutExercise(order: order)
        model.id = id
        model.supersetGroup = supersetGroup
        model.skippedBecauseBusy = skippedBecauseBusy
        return model
    }
}

struct SetEntryRecord: Codable, Sendable, Equatable {
    var id: UUID
    var workoutExerciseID: UUID?
    var order: Int
    var type: String
    var side: String
    var participant: String
    var weight: Double?
    var reps: Int?
    var rir: Int?
    var bodyweightSnapshot: Double?
    var addedWeight: Double?
    var assistWeight: Double?
    var durationSeconds: Double?
    var distanceMeters: Double?
    var incline: Double?
    var speedMetersPerSecond: Double?
    var watts: Double?
    var level: Int?
    /// Seit Schema V2; fehlt in älteren Backups.
    var partialReps: Int?
    /// Seit Schema V7: 2 = Gewicht je Hand bei zwei Hanteln.
    var implementCount: Int?
    /// Griff, Sauberkeit, Band und Weste, seit Schema V4; fehlen in älteren Backups.
    var grip: String?
    var repQuality: String?
    var band: String?
    var wornLoad: String?
    var completedAt: Date?

    init(_ model: SetEntry) {
        id = model.id
        workoutExerciseID = model.workoutExercise?.id
        order = model.order
        type = model.typeRaw
        side = model.sideRaw
        participant = model.participantRaw
        weight = model.weight
        reps = model.reps
        rir = model.rir
        bodyweightSnapshot = model.bodyweightSnapshot
        addedWeight = model.addedWeight
        assistWeight = model.assistWeight
        durationSeconds = model.durationSeconds
        distanceMeters = model.distanceMeters
        incline = model.incline
        speedMetersPerSecond = model.speedMetersPerSecond
        watts = model.watts
        level = model.level
        partialReps = model.partialReps
        implementCount = model.implementCount
        grip = model.gripRaw
        repQuality = model.repQualityRaw
        band = model.bandRaw
        wornLoad = model.wornLoadRaw
        completedAt = model.completedAt
    }

    func makeModel() -> SetEntry {
        let model = SetEntry(order: order)
        model.id = id
        model.typeRaw = type
        model.sideRaw = side
        model.participantRaw = participant
        model.weight = weight
        model.reps = reps
        model.rir = rir
        model.bodyweightSnapshot = bodyweightSnapshot
        model.addedWeight = addedWeight
        model.assistWeight = assistWeight
        model.durationSeconds = durationSeconds
        model.distanceMeters = distanceMeters
        model.incline = incline
        model.speedMetersPerSecond = speedMetersPerSecond
        model.watts = watts
        model.level = level
        model.partialReps = partialReps
        model.implementCount = implementCount
        model.gripRaw = grip
        model.repQualityRaw = repQuality
        model.bandRaw = band
        model.wornLoadRaw = wornLoad
        model.completedAt = completedAt
        return model
    }
}

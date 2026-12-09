import Domain
import Foundation
import Persistence
import SwiftData

extension GravityBackup {
    /// Liest alle Daten aus der Datenbank in ein Backup.
    @MainActor
    static func snapshot(
        of context: ModelContext,
        createdAt: Date,
        appVersion: String,
        defaults: UserDefaults = .standard
    ) throws -> GravityBackup {
        var backup = GravityBackup(createdAt: createdAt, appVersion: appVersion)
        backup.exercises = try context.fetch(FetchDescriptor<Exercise>()).map(ExerciseRecord.init)
        backup.exerciseVariants = try context.fetch(FetchDescriptor<ExerciseVariant>()).map(ExerciseVariantRecord.init)
        backup.muscleTargets = try context.fetch(FetchDescriptor<MuscleTarget>()).map(MuscleTargetRecord.init)
        backup.exerciseNotes = try context.fetch(FetchDescriptor<ExerciseNote>()).map(ExerciseNoteRecord.init)
        backup.exerciseAlternatives = try context.fetch(FetchDescriptor<ExerciseAlternative>())
            .map(ExerciseAlternativeRecord.init)
        backup.plans = try context.fetch(FetchDescriptor<Plan>()).map(PlanRecord.init)
        backup.planDays = try context.fetch(FetchDescriptor<PlanDay>()).map(PlanDayRecord.init)
        backup.planExercises = try context.fetch(FetchDescriptor<PlanExercise>()).map(PlanExerciseRecord.init)
        backup.plannedSets = try context.fetch(FetchDescriptor<PlannedSet>()).map(PlannedSetRecord.init)
        backup.mesocycles = try context.fetch(FetchDescriptor<Mesocycle>()).map(MesocycleRecord.init)
        backup.mesocycleWeeks = try context.fetch(FetchDescriptor<MesocycleWeek>()).map(MesocycleWeekRecord.init)
        backup.workoutTemplates = try context.fetch(FetchDescriptor<WorkoutTemplate>()).map(WorkoutTemplateRecord.init)
        backup.workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
            .map(WorkoutRecord.init)
        backup.workoutExercises = try context.fetch(FetchDescriptor<WorkoutExercise>()).map(WorkoutExerciseRecord.init)
        backup.setEntries = try context.fetch(FetchDescriptor<SetEntry>()).map(SetEntryRecord.init)
        backup.bodyMeasurements = try context.fetch(FetchDescriptor<BodyMeasurement>(sortBy: [SortDescriptor(\.date)]))
            .map(BodyMeasurementRecord.init)
        backup.painNotes = try context.fetch(FetchDescriptor<PainNote>()).map(PainNoteRecord.init)
        backup.plateInventory = try context.fetch(FetchDescriptor<PlateInventory>()).map(PlateInventoryRecord.init)
        backup.barProfiles = try context.fetch(FetchDescriptor<BarProfile>()).map(BarProfileRecord.init)
        backup.importRecords = try context.fetch(FetchDescriptor<ImportRecord>()).map(ImportedItemRecord.init)
        backup.goals = defaults.string(forKey: TrainingGoals.storageKey).flatMap(TrainingGoals.init(rawValue:))?.items ?? []
        return backup
    }
}

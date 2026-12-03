import Foundation
import Persistence
import SwiftData

extension GravityBackup {
    /// Ersetzt alle Daten der Datenbank durch den Inhalt des Backups.
    ///
    /// Löschen und Einfügen laufen in einem gemeinsamen `save()`. Schlägt etwas fehl,
    /// wird der Kontext zurückgesetzt und die bisherigen Daten bleiben unverändert.
    @MainActor
    func restore(into context: ModelContext) throws {
        do {
            try Self.deleteAll(in: context)
            insertAll(into: context)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Löscht Objekt für Objekt statt per Stapel-Löschung, damit SwiftData die
    /// Beziehungen sauber auflöst.
    @MainActor
    private static func deleteAll(in context: ModelContext) throws {
        try deleteEach(Workout.self, in: context)
        try deleteEach(WorkoutExercise.self, in: context)
        try deleteEach(SetEntry.self, in: context)
        try deleteEach(WorkoutTemplate.self, in: context)
        try deleteEach(Mesocycle.self, in: context)
        try deleteEach(MesocycleWeek.self, in: context)
        try deleteEach(Plan.self, in: context)
        try deleteEach(PlanDay.self, in: context)
        try deleteEach(PlanExercise.self, in: context)
        try deleteEach(PlannedSet.self, in: context)
        try deleteEach(Exercise.self, in: context)
        try deleteEach(ExerciseVariant.self, in: context)
        try deleteEach(MuscleTarget.self, in: context)
        try deleteEach(ExerciseNote.self, in: context)
        try deleteEach(ExerciseAlternative.self, in: context)
        try deleteEach(BodyMeasurement.self, in: context)
        try deleteEach(PainNote.self, in: context)
        try deleteEach(PlateInventory.self, in: context)
        try deleteEach(BarProfile.self, in: context)
        try deleteEach(ImportRecord.self, in: context)
    }

    @MainActor
    private static func deleteEach<Model: PersistentModel>(_ type: Model.Type, in context: ModelContext) throws {
        for model in try context.fetch(FetchDescriptor<Model>()) {
            context.delete(model)
        }
    }

    /// Legt alle Objekte an und verknüpft sie anschließend über ihre UUIDs.
    /// Verweise auf fehlende Objekte bleiben leer, statt den Import abzubrechen.
    @MainActor
    private func insertAll(into context: ModelContext) {
        let catalog = insertExercises(into: context)
        let plans = insertPlans(into: context, catalog: catalog)
        insertWorkouts(into: context, catalog: catalog, planDays: plans.days)
        insertStandalone(into: context)
    }

    @MainActor
    private func insertExercises(into context: ModelContext) -> Catalog {
        let exercises = Self.insert(self.exercises, into: context) { $0.makeModel() }
        let variants = Self.insert(exerciseVariants, into: context) { $0.makeModel() }
        for (record, model) in zip(exerciseVariants, variants.models) {
            model.exercise = exercises[record.exerciseID]
        }
        for record in muscleTargets {
            let model = record.makeModel()
            context.insert(model)
            model.exercise = exercises[record.exerciseID]
        }
        for record in exerciseNotes {
            let model = record.makeModel()
            context.insert(model)
            model.exercise = exercises[record.exerciseID]
            model.variant = variants[record.variantID]
        }
        for record in exerciseAlternatives {
            let model = record.makeModel()
            context.insert(model)
            model.exercise = exercises[record.exerciseID]
            model.alternative = exercises[record.alternativeID]
        }
        return Catalog(exercises: exercises, variants: variants)
    }

    @MainActor
    private func insertPlans(into context: ModelContext, catalog: Catalog) -> (plans: ModelLookup<Plan>, days: ModelLookup<PlanDay>) {
        let plans = Self.insert(self.plans, into: context) { $0.makeModel() }
        let days = Self.insert(planDays, into: context) { $0.makeModel() }
        let templates = Self.insert(workoutTemplates, into: context) { $0.makeModel() }
        let entries = Self.insert(planExercises, into: context) { $0.makeModel() }
        let mesocycles = Self.insert(self.mesocycles, into: context) { $0.makeModel() }

        for (record, model) in zip(planDays, days.models) {
            model.plan = plans[record.planID]
        }
        for (record, model) in zip(planExercises, entries.models) {
            model.planDay = days[record.planDayID]
            model.template = templates[record.templateID]
            model.exercise = catalog.exercises[record.exerciseID]
            model.variant = catalog.variants[record.variantID]
        }
        for record in plannedSets {
            let model = record.makeModel()
            context.insert(model)
            model.planExercise = entries[record.planExerciseID]
        }
        for record in mesocycleWeeks {
            let model = record.makeModel()
            context.insert(model)
            model.mesocycle = mesocycles[record.mesocycleID]
            model.plan = plans[record.planID]
        }
        return (plans, days)
    }

    @MainActor
    private func insertWorkouts(into context: ModelContext, catalog: Catalog, planDays: ModelLookup<PlanDay>) {
        let workouts = Self.insert(self.workouts, into: context) { $0.makeModel() }
        let entries = Self.insert(workoutExercises, into: context) { $0.makeModel() }
        for (record, model) in zip(self.workouts, workouts.models) {
            model.planDay = planDays[record.planDayID]
        }
        for (record, model) in zip(workoutExercises, entries.models) {
            model.workout = workouts[record.workoutID]
            model.exercise = catalog.exercises[record.exerciseID]
            model.variant = catalog.variants[record.variantID]
        }
        for record in setEntries {
            let model = record.makeModel()
            context.insert(model)
            model.workoutExercise = entries[record.workoutExerciseID]
        }
    }

    /// Modelle ohne Beziehungen.
    @MainActor
    private func insertStandalone(into context: ModelContext) {
        bodyMeasurements.forEach { context.insert($0.makeModel()) }
        painNotes.forEach { context.insert($0.makeModel()) }
        plateInventory.forEach { context.insert($0.makeModel()) }
        barProfiles.forEach { context.insert($0.makeModel()) }
        importRecords.forEach { context.insert($0.makeModel()) }
    }

    @MainActor
    private static func insert<Record: BackupRecord, Model: PersistentModel>(
        _ records: [Record],
        into context: ModelContext,
        make: (Record) -> Model
    ) -> ModelLookup<Model> {
        let models = records.map(make)
        for model in models {
            context.insert(model)
        }
        return ModelLookup(ids: records.map(\.id), models: models)
    }
}

/// Übungen und Geräte, auf die Pläne und Trainings verweisen.
private struct Catalog {
    let exercises: ModelLookup<Exercise>
    let variants: ModelLookup<ExerciseVariant>
}

/// Findet eingefügte Objekte über ihre UUID wieder.
private struct ModelLookup<Model: PersistentModel> {
    let models: [Model]
    private let byID: [UUID: Model]

    init(ids: [UUID], models: [Model]) {
        self.models = models
        byID = Dictionary(zip(ids, models)) { first, _ in first }
    }

    subscript(id: UUID?) -> Model? {
        id.flatMap { byID[$0] }
    }
}

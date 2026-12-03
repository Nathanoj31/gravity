import Domain
import Foundation
import Persistence
import SwiftData

/// Ein kleiner, aber vollständiger Datenbestand: jedes Modell mindestens einmal, alle Beziehungen belegt.
@MainActor
enum SampleData {
    static func fill(_ context: ModelContext, start: Date) throws {
        let catalog = insertExercises(into: context)
        let day = insertPlans(into: context, start: start, catalog: catalog)
        insertWorkout(into: context, start: start, day: day, catalog: catalog)

        context.insert(BodyMeasurement(kind: .bodyWeight, value: 84.3, date: start))
        context.insert(PainNote(text: "Schulter links", severity: PainSeverity(2), muscle: .frontDelts))
        context.insert(PlateInventory(plateWeight: 1.25, pairCount: 2))
        context.insert(BarProfile(name: "Olympia", weight: 20))
        context.insert(ImportRecord(source: .appleHealth, externalID: "HK-1"))
        try context.save()
    }

    private struct Catalog {
        let bench: Exercise
        let dips: Exercise
        let hammer: ExerciseVariant
    }

    private static func insertExercises(into context: ModelContext) -> Catalog {
        let bench = Exercise(name: "Bankdrücken", kind: .weightReps, equipment: .barbell)
        bench.repRange = RepRange(lower: 6, upper: 10)
        let dips = Exercise(name: "Dips", kind: .bodyweight, equipment: .bodyweight)
        let hammer = ExerciseVariant(name: "Hammer Strength", equipment: .machine, weightStep: 5)
        hammer.conversionFactor = 0.8
        let target = MuscleTarget(muscle: .chest, role: .primary)
        let note = ExerciseNote(text: "Sitz auf Stufe 4; Lehne \"flach\"")
        let alternative = ExerciseAlternative(order: 0)
        [bench, dips].forEach { context.insert($0) }
        context.insert(hammer)
        context.insert(target)
        context.insert(note)
        context.insert(alternative)
        hammer.exercise = bench
        target.exercise = bench
        note.exercise = bench
        note.variant = hammer
        alternative.exercise = bench
        alternative.alternative = dips
        return Catalog(bench: bench, dips: dips, hammer: hammer)
    }

    private static func insertPlans(
        into context: ModelContext,
        start: Date,
        catalog: Catalog
    ) -> PlanDay {
        let plan = Plan(name: "Push/Pull")
        let day = PlanDay(name: "Push", order: 0)
        let planEntry = PlanExercise(order: 0)
        let plannedSet = PlannedSet(order: 0)
        plannedSet.targetReps = 8
        let template = WorkoutTemplate(name: "Schnell")
        let templateEntry = PlanExercise(order: 0)
        let cycle = Mesocycle(name: "Block 1", startDate: start)
        let week = MesocycleWeek(index: 0, isDeload: true)
        for model in [plan, day, planEntry, plannedSet, template, templateEntry, cycle, week] as [any PersistentModel] {
            context.insert(model)
        }
        day.plan = plan
        planEntry.planDay = day
        planEntry.exercise = catalog.bench
        planEntry.variant = catalog.hammer
        plannedSet.planExercise = planEntry
        templateEntry.template = template
        templateEntry.exercise = catalog.dips
        week.mesocycle = cycle
        week.plan = plan
        return day
    }

    private static func insertWorkout(
        into context: ModelContext,
        start: Date,
        day: PlanDay,
        catalog: Catalog
    ) {
        let workout = Workout(startedAt: start)
        workout.endedAt = start.addingTimeInterval(3_600)
        workout.lockerNumber = "112"
        let entry = WorkoutExercise(order: 0)
        let first = SetEntry(order: 0, type: .warmup)
        first.weight = 40
        first.reps = 12
        first.completedAt = start.addingTimeInterval(60)
        let second = SetEntry(order: 1)
        second.weight = 82.5
        second.reps = 8
        second.rir = 2
        second.completedAt = start.addingTimeInterval(300)
        for model in [workout, entry, first, second] as [any PersistentModel] {
            context.insert(model)
        }
        workout.planDay = day
        entry.workout = workout
        entry.exercise = catalog.bench
        entry.variant = catalog.hammer
        first.workoutExercise = entry
        second.workoutExercise = entry
    }
}

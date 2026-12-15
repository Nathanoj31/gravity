import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct PlanRepositoryTests {
    private let container: ModelContainer
    private let plans: SwiftDataPlanRepository
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let start = Date(timeIntervalSince1970: 1_764_756_000)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        plans = SwiftDataPlanRepository(context: context)
        workouts = SwiftDataWorkoutRepository(context: context)
        exercises = SwiftDataExerciseRepository(context: context)
    }

    @Test func createsPlanWithDaysAndExercises() throws {
        let plan = try plans.createPlan(name: " PPL ", dayNames: ["Push", "Pull", "Beine"])
        #expect(plan.name == "PPL")
        #expect(plan.orderedDays.map(\.name) == ["Push", "Pull", "Beine"])

        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        let push = try #require(plan.orderedDays.first)
        let entry = try plans.addExercise(bench, variant: nil, to: push)
        #expect(entry.workingSetCount == 3)
        try plans.setWorkingSetCount(5, of: entry)
        #expect(entry.workingSetCount == 5)
        try plans.setWorkingSetCount(2, of: entry)
        #expect(entry.workingSetCount == 2)

        #expect(throws: PlanRepositoryError.emptyName) { try plans.createPlan(name: "  ", dayNames: []) }
    }

    @Test func addedSetsCopyTheLastTargetsAndRemovalRenumbers() throws {
        let plan = try plans.createPlan(name: "Push", dayNames: ["A"])
        let day = try #require(plan.orderedDays.first)
        let entry = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Bank"), to: nil), variant: nil, to: day)
        let last = try #require(entry.orderedSets.last)
        last.targetWeight = 80
        last.targetReps = 8
        try plans.save()

        let added = try plans.addSet(to: entry)
        #expect(entry.orderedSets.count == 4)
        #expect(added.targetWeight == 80)
        #expect(added.targetReps == 8)

        try plans.remove(try #require(entry.orderedSets.first))
        #expect(entry.orderedSets.map(\.order) == [0, 1, 2])
    }

    @Test func nextDayRotatesThroughTheSplit() throws {
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push", "Pull", "Beine"])
        let days = plan.orderedDays
        #expect(plans.nextDay(of: plan)?.name == "Push")

        try finishWorkout(on: days[0], at: start)
        #expect(plans.nextDay(of: plan)?.name == "Pull")
        try finishWorkout(on: days[2], at: start.addingTimeInterval(86_400))
        #expect(plans.nextDay(of: plan)?.name == "Push")

        try plans.move(days[2], to: 0)
        #expect(plan.orderedDays.map(\.name) == ["Beine", "Push", "Pull"])
    }

    @Test func supersetsAreNormalizedWhenRemoving() throws {
        let plan = try plans.createPlan(name: "Oberkörper", dayNames: ["A"])
        let day = try #require(plan.orderedDays.first)
        let first = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Rudern"), to: nil), variant: nil, to: day)
        let second = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Bank"), to: nil), variant: nil, to: day)
        try plans.toggleSuperset(first)
        #expect(first.supersetGroup != nil && first.supersetGroup == second.supersetGroup)
        try plans.remove(second)
        #expect(first.supersetGroup == nil)
        #expect(first.order == 0)
    }

    @Test func templateCopiesExercisesAndSetTypes() throws {
        let squat = try exercises.save(ExerciseDraft(name: "Kniebeuge"), to: nil)
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        let entry = try workouts.addExercise(squat, variant: nil, to: workout)
        try workouts.addSet(to: entry, type: .warmup, sides: [.both])
        try workouts.addSet(to: entry, type: .working, sides: [.both])
        try workouts.addSet(to: entry, type: .working, sides: [.both])

        let template = try plans.createTemplate(named: "Beine schnell", from: workout)
        let planned = try #require(template.orderedExercises.first)
        #expect(planned.exercise?.name == "Kniebeuge")
        #expect(planned.orderedSets.map(\.type) == [.warmup, .working, .working])
        #expect(try plans.templates().count == 1)
    }

    @Test func mesocycleHasWeeksAndDeload() throws {
        let plan = try plans.createPlan(name: "Block", dayNames: ["A"])
        let mesocycle = try plans.startMesocycle(for: plan, weeks: 5, weeklyIncreasePercent: 2.5, deloadLastWeek: true, start: start)
        #expect(mesocycle.orderedWeeks.count == 5)
        #expect(mesocycle.orderedWeeks.map(\.isDeload) == [false, false, false, false, true])
        #expect(plan.activeMesocycle?.id == mesocycle.id)
        #expect(mesocycle.weekIndex(at: start.addingTimeInterval(8 * 86_400)) == 1)
        #expect(mesocycle.weekIndex(at: start.addingTimeInterval(40 * 86_400)) == nil)
        #expect(mesocycle.plannedIncreasePercent(inWeek: 2) == 5)
        #expect(mesocycle.plannedIncreasePercent(inWeek: 4) == nil)

        let next = try plans.startMesocycle(for: plan, weeks: 4, weeklyIncreasePercent: nil, deloadLastWeek: false, start: start)
        #expect(mesocycle.isArchived)
        #expect(plan.activeMesocycle?.id == next.id)
    }

    @Test func currentWeekCanBeChanged() throws {
        let plan = try plans.createPlan(name: "Block", dayNames: ["A"])
        let mesocycle = try plans.startMesocycle(for: plan, weeks: 4, weeklyIncreasePercent: nil, deloadLastWeek: false, start: start)
        let now = start.addingTimeInterval(3 * 86_400)
        #expect(mesocycle.weekIndex(at: now) == 0)

        try plans.setCurrentWeek(2, of: mesocycle, now: now)
        #expect(mesocycle.weekIndex(at: now) == 2)
        try plans.setCurrentWeek(9, of: mesocycle, now: now)
        #expect(mesocycle.weekIndex(at: now) == 3)
    }

    @Test func duplicateCopiesDaysExercisesAndSupersets() throws {
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push", "Pull"])
        let push = try #require(plan.orderedDays.first)
        let bench = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Bank"), to: nil), variant: nil, to: push)
        _ = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Dips"), to: nil), variant: nil, to: push)
        try plans.toggleSuperset(bench)
        let firstSet = try #require(bench.orderedSets.first)
        firstSet.targetWeight = 80
        try plans.save()
        _ = try plans.startMesocycle(for: plan, weeks: 4, weeklyIncreasePercent: nil, deloadLastWeek: false, start: start)

        let copy = try plans.duplicate(plan)
        #expect(copy.id != plan.id)
        #expect(copy.name == "PPL (Kopie)")
        #expect(copy.orderedDays.map(\.name) == ["Push", "Pull"])
        let copied = try #require(copy.orderedDays.first).orderedExercises
        #expect(copied.map { $0.exercise?.name } == ["Bank", "Dips"])
        #expect(copied.map(\.supersetGroup) == [1, 1])
        #expect(copied.first?.orderedSets.count == 3)
        #expect(copied.first?.orderedSets.first?.targetWeight == 80)
        #expect(copy.activeMesocycle == nil)
        #expect(plan.orderedDays.first?.orderedExercises.count == 2)
    }

    @Test func replacementCandidatesPreferStoredAlternatives() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken", primaryMuscles: [.chest, .triceps]), to: nil)
        let flies = try exercises.save(ExerciseDraft(name: "Butterfly", primaryMuscles: [.chest]), to: nil)
        let dips = try exercises.save(ExerciseDraft(name: "Dips", primaryMuscles: [.chest, .triceps]), to: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls", primaryMuscles: [.biceps]), to: nil)
        try exercises.addAlternative(flies, to: bench)

        let candidates = bench.replacementCandidates(among: [bench, flies, dips, curls])
        #expect(candidates.map(\.name) == ["Butterfly", "Dips"])
        try exercises.removeAlternative(flies, from: bench)
        #expect(bench.orderedAlternatives.isEmpty)
    }

    private func finishWorkout(on day: PlanDay, at date: Date) throws {
        let workout = try workouts.createPastWorkout(start: date, end: date.addingTimeInterval(3_600))
        workout.planDay = day
        try workouts.save()
    }
}

@MainActor
struct UpNextPlanDayTests {
    @Test func picksTheLastUsedPlanAndKnowsWhatWasTrainedToday() throws {
        let container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        let plans = SwiftDataPlanRepository(context: context)
        let workouts = SwiftDataWorkoutRepository(context: context)
        let now = Date(timeIntervalSince1970: 1_764_756_000)

        #expect(UpNextPlanDay.find(in: [], now: now) == nil)

        let old = try plans.createPlan(name: "Ganzkörper", dayNames: ["A"])
        old.lastUsedAt = now.addingTimeInterval(-30 * 86_400)
        let ppl = try plans.createPlan(name: "PPL", dayNames: ["Push", "Pull", "Beine"])
        ppl.lastUsedAt = now.addingTimeInterval(-3_600)

        var upNext = try #require(UpNextPlanDay.find(in: [old, ppl], now: now))
        #expect(upNext.plan.name == "PPL")
        #expect(upNext.day.name == "Push")
        #expect(upNext.doneToday == nil)

        let workout = try workouts.createPastWorkout(start: now.addingTimeInterval(-7_200), end: now.addingTimeInterval(-3_600))
        workout.planDay = ppl.orderedDays[0]
        try workouts.save()

        upNext = try #require(UpNextPlanDay.find(in: [old, ppl], now: now))
        #expect(upNext.day.name == "Pull")
        #expect(upNext.doneToday?.name == "Push")

        let tomorrow = try #require(UpNextPlanDay.find(in: [ppl], now: now.addingTimeInterval(86_400)))
        #expect(tomorrow.day.name == "Pull")
        #expect(tomorrow.doneToday == nil)
    }

    /// Variante A (15.12.2026): Nach Push schlägt Gravity Pull vor, man kann trotzdem nochmal Push wählen.
    @Test func choosingAnotherDayKeepsThePlanAndDropsTheSchedule() throws {
        let container = try GravityModelContainer.make(.inMemory)
        let plans = SwiftDataPlanRepository(context: container.mainContext)
        let workouts = SwiftDataWorkoutRepository(context: container.mainContext)
        let now = Date(timeIntervalSince1970: 1_764_756_000)
        let ppl = try plans.createPlan(name: "PPL", dayNames: ["Push", "Pull", "Beine"])
        let push = ppl.orderedDays[0]
        let start = now.addingTimeInterval(-86_400)
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        workout.planDay = push
        try workouts.save()

        let suggestion = try #require(UpNextPlanDay.find(in: [ppl], now: now))
        #expect(suggestion.day.name == "Pull")
        #expect(!suggestion.isChosen)
        #expect(push.lastFinishedAt == start)
        #expect(ppl.orderedDays[2].lastFinishedAt == nil)

        let chosen = suggestion.choosing(dayID: push.id)
        #expect(chosen.day.name == "Push")
        #expect(chosen.isChosen)
        #expect(chosen.plan.name == "PPL")
        #expect(chosen.date == nil)

        // Der Vorschlag selbst oder eine fremde ID ändern nichts.
        #expect(!suggestion.choosing(dayID: suggestion.day.id).isChosen)
        #expect(suggestion.choosing(dayID: UUID()).day.name == "Pull")
        #expect(suggestion.choosing(dayID: nil).day.name == "Pull")
    }
}

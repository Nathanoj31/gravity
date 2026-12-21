import Domain
import Foundation
import Persistence
import ProgressionEngine
import SwiftData
import Testing
@testable import WorkoutSession

@MainActor
struct CoachingTests {
    private let container: ModelContainer
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let plans: SwiftDataPlanRepository
    private let body: SwiftDataBodyMeasurementRepository
    private let start = Date(timeIntervalSince1970: 1_764_756_000)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        workouts = SwiftDataWorkoutRepository(context: context)
        exercises = SwiftDataExerciseRepository(context: context)
        plans = SwiftDataPlanRepository(context: context)
        body = SwiftDataBodyMeasurementRepository(context: context)
    }

    private func editor(for workout: Workout, mode: WorkoutEditor.Mode = .live) -> WorkoutEditor {
        WorkoutEditor(workout: workout, mode: mode, workouts: workouts, bodyMeasurements: body)
    }

    private func liveWorkout() throws -> WorkoutEditor {
        editor(for: try workouts.startWorkout(at: start.addingTimeInterval(86_400), source: .live, lockerNumber: nil))
    }

    /// Abgeschlossenes Training mit den Sätzen `weight × reps` und RIR.
    private func logPrevious(_ exercise: Exercise, weight: Double, reps: [Int], rir: Int?) throws {
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        let past = editor(for: workout, mode: .past)
        past.add(exercise)
        let entry = try #require(past.exercises.first)
        for group in entry.setGroups {
            past.delete(group)
        }
        for repCount in reps {
            past.addSet(to: entry)
            let group = try #require(entry.setGroups.last)
            past.apply(SetValues(weight: weight, reps: repCount), to: group)
            for set in group.sets {
                set.rir = rir
            }
            past.toggleCompletion(of: group, in: entry)
        }
    }

    @Test func planDayBlueprintCreatesExercisesSetsAndSupersets() throws {
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push"])
        let day = try #require(plan.orderedDays.first)
        let bench = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Bank"), to: nil), variant: nil, to: day)
        _ = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Flys"), to: nil), variant: nil, to: day)
        try plans.setWorkingSetCount(4, of: bench)
        try plans.toggleSuperset(bench)

        let live = try liveWorkout()
        live.apply(WorkoutBlueprint(day: day))
        #expect(live.exercises.map { $0.exercise?.name } == ["Bank", "Flys"])
        #expect(live.exercises.map { $0.setGroups.count } == [4, 3])
        #expect(live.continuesSuperset(try #require(live.exercises.first)))
        #expect(live.workout.planDay?.id == day.id)
        #expect(live.workout.title == "Push")
        #expect(plan.lastUsedAt == live.workout.startedAt)
    }

    @Test func pastWorkoutFromPlanDayKeepsLaterLastUsedDate() throws {
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push"])
        let day = try #require(plan.orderedDays.first)
        _ = try plans.addExercise(try exercises.save(ExerciseDraft(name: "Bank"), to: nil), variant: nil, to: day)
        let recent = start.addingTimeInterval(5 * 86_400)
        plan.lastUsedAt = recent

        // Nachgetragen für einen Tag davor: Übungen kommen aus dem Plan, „zuletzt genutzt“ bleibt.
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        let past = editor(for: workout, mode: .past)
        past.apply(WorkoutBlueprint(day: day))
        #expect(past.exercises.map { $0.exercise?.name } == ["Bank"])
        #expect(past.exercises.first?.setGroups.count == 3)
        #expect(workout.planDay?.id == day.id)
        #expect(plan.lastUsedAt == recent)
    }

    @Test func overloadSuggestsMoreWeightAtTopOfRange() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        bench.repRange = RepRange(lower: 8, upper: 12)
        bench.targetRIR = 1
        try logPrevious(bench, weight: 80, reps: [12, 12], rir: 2)

        let live = try liveWorkout()
        live.add(bench)
        let entry = try #require(live.exercises.first)
        let suggestion = try #require(live.overloadSuggestion(for: entry))
        #expect(suggestion == .increaseWeight(weight: 82.5, reps: 8))
        live.applyOverload(suggestion, to: entry)
        #expect(entry.setGroups.allSatisfy { $0.sets.first?.weight == 82.5 && $0.sets.first?.reps == 8 })
        #expect(!live.needsCalibration(entry))
    }

    @Test func heavierWeightIsOnlyOfferedNotFilledIn() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        bench.repRange = RepRange(lower: 8, upper: 12)
        bench.targetRIR = 1
        try logPrevious(bench, weight: 80, reps: [12, 12], rir: 2)

        let live = try liveWorkout()
        live.add(bench)
        let entry = try #require(live.exercises.first)
        let first = try #require(entry.setGroups.first)
        let set = try #require(first.sets.first)

        // Der Satz zeigt weiter das letzte Mal, das neue Gewicht steht nur als Angebot daneben.
        let shown = live.placeholder(for: set, in: entry)
        #expect(shown?.weight == 80 && shown?.reps == 12)
        let offer = try #require(live.progressionOffer(for: entry))
        #expect(offer.direction == .heavier)
        #expect(offer.weight == 82.5 && offer.reps == 8)
        #expect(offer.previousWeight == 80 && offer.targetReps == 12)

        live.acceptProgressionOffer(offer, for: entry)
        #expect(entry.setGroups.allSatisfy { $0.sets.first?.weight == 82.5 && $0.sets.first?.reps == 8 })
        #expect(live.progressionOffer(for: entry) == nil)

        // Rückgängig stellt die leeren Felder wieder her, das Angebot ist zurück.
        live.undo()
        #expect(set.weight == nil)
        #expect(live.progressionOffer(for: entry) != nil)
    }

    @Test func declinedOfferStaysHiddenAndCheckingKeepsLastTime() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        bench.repRange = RepRange(lower: 8, upper: 12)
        try logPrevious(bench, weight: 80, reps: [12, 12], rir: 2)

        let live = try liveWorkout()
        live.add(bench)
        let entry = try #require(live.exercises.first)
        #expect(live.progressionOffer(for: entry) != nil)
        live.declineProgressionOffer(for: entry)
        #expect(live.progressionOffer(for: entry) == nil)

        let first = try #require(entry.setGroups.first)
        live.toggleCompletion(of: first, in: entry)
        #expect(first.sets.first?.weight == 80)
    }

    @Test func offerDisappearsAfterFirstWorkingSet() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        bench.repRange = RepRange(lower: 8, upper: 12)
        try logPrevious(bench, weight: 80, reps: [12, 12], rir: 2)

        let live = try liveWorkout()
        live.add(bench)
        let entry = try #require(live.exercises.first)
        live.toggleCompletion(of: try #require(entry.setGroups.first), in: entry)
        #expect(live.progressionOffer(for: entry) == nil)
    }

    @Test func sameWeightTargetStaysPlaceholder() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        bench.repRange = RepRange(lower: 8, upper: 12)
        try logPrevious(bench, weight: 80, reps: [10, 9], rir: 2)

        let live = try liveWorkout()
        live.add(bench)
        let entry = try #require(live.exercises.first)
        let set = try #require(entry.setGroups.first?.sets.first)
        let shown = live.placeholder(for: set, in: entry)
        #expect(shown?.weight == 80 && shown?.reps == 10)
        #expect(live.progressionOffer(for: entry) == nil)
    }

    @Test func warmupsGoBeforeWorkingSets() throws {
        let squat = try exercises.save(
            ExerciseDraft(name: "Kniebeuge", equipment: .barbell, primaryMuscles: [.quads, .glutes]),
            to: nil
        )
        let live = try liveWorkout()
        live.add(squat)
        let entry = try #require(live.exercises.first)
        for group in entry.setGroups {
            live.apply(SetValues(weight: 100, reps: 5), to: group)
        }
        live.addWarmups(to: entry)

        // Höchstens zwei Aufwärmsätze für Grundübungen.
        let groups = entry.setGroups
        #expect(groups.map(\.type) == [.warmup, .warmup, .working])
        #expect(groups.compactMap { $0.sets.first?.weight } == [50, 75, 100])
        live.addWarmups(to: entry)
        #expect(entry.setGroups.count == 3)
    }

    @Test func automaticWarmupsOnlyBeforeFirstExercisePerMuscle() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken", equipment: .barbell, primaryMuscles: [.chest]), to: nil)
        let incline = try exercises.save(ExerciseDraft(name: "Schrägbank", equipment: .dumbbell, primaryMuscles: [.chest]), to: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls", equipment: .dumbbell, primaryMuscles: [.biceps]), to: nil)
        try logPrevious(bench, weight: 80, reps: [8, 8], rir: 2)
        try logPrevious(incline, weight: 30, reps: [10], rir: 2)
        try logPrevious(curls, weight: 15, reps: [10], rir: 2)

        let live = try liveWorkout()
        live.addsWarmupsAutomatically = true
        live.add(bench)
        live.add(incline)
        live.add(curls)

        let warmups = live.exercises.map { entry in entry.setGroups.count { $0.type == .warmup } }
        // Bankdrücken zwei (Grundübung), Schrägbank keine (Brust ist warm), Curls einen (Isolation).
        #expect(warmups == [2, 0, 1])

        // Nicht gemachte Aufwärmsätze verschwinden beim Beenden.
        let first = try #require(live.exercises.first)
        live.toggleCompletion(of: try #require(first.setGroups.first), in: first)
        live.removeOpenWarmups()
        #expect(live.exercises.map { entry in entry.setGroups.count { $0.type == .warmup } } == [1, 0, 0])
    }

    @Test func automaticWarmupsOncePerShoulderAndNotLostWithoutWeight() throws {
        let fly = try exercises.save(ExerciseDraft(name: "Butterfly", equipment: .machine, primaryMuscles: [.chest]), to: nil)
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken", equipment: .barbell, primaryMuscles: [.chest]), to: nil)
        let press = try exercises.save(ExerciseDraft(name: "Schulterdrücken", equipment: .dumbbell, primaryMuscles: [.frontDelts]), to: nil)
        let raises = try exercises.save(ExerciseDraft(name: "Seitheben", equipment: .dumbbell, primaryMuscles: [.sideDelts]), to: nil)
        // Butterfly hat noch kein Gewicht, die anderen schon.
        try logPrevious(bench, weight: 80, reps: [8], rir: 2)
        try logPrevious(press, weight: 24, reps: [8], rir: 2)
        try logPrevious(raises, weight: 10, reps: [12], rir: 2)

        let live = try liveWorkout()
        live.addsWarmupsAutomatically = true
        for exercise in [fly, bench, press, raises] { live.add(exercise) }

        let warmups = live.exercises.map { entry in entry.setGroups.count { $0.type == .warmup } }
        // Butterfly ohne Gewicht keine, darum wärmt Bankdrücken die Brust auf. Schulter nur einmal.
        #expect(warmups[0] == 0)
        #expect(warmups[1] > 0)
        #expect(warmups[2] > 0)
        #expect(warmups[3] == 0)
    }

    @Test func dragJoinsSupersetAndMovesExercises() throws {
        let rows = try exercises.save(ExerciseDraft(name: "Rudern"), to: nil)
        let press = try exercises.save(ExerciseDraft(name: "Drücken"), to: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls"), to: nil)
        let dips = try exercises.save(ExerciseDraft(name: "Dips"), to: nil)
        let live = try liveWorkout()
        for exercise in [rows, press, curls, dips] {
            live.add(exercise)
        }
        let names = { live.exercises.map { $0.exercise?.name ?? "" } }
        let entry = { (name: String) in try #require(live.exercises.first { $0.exercise?.name == name }) }

        // Dips auf Rudern ziehen: Dips rückt direkt hinter Rudern, beide bilden einen Supersatz.
        live.joinSuperset(try entry("Dips"), with: try entry("Rudern"))
        #expect(names() == ["Rudern", "Dips", "Drücken", "Curls"])
        #expect(live.continuesSuperset(try entry("Rudern")))

        // Ein dritter kommt ans Ende der Gruppe.
        live.joinSuperset(try entry("Curls"), with: try entry("Rudern"))
        #expect(names() == ["Rudern", "Dips", "Curls", "Drücken"])
        #expect(live.continuesSuperset(try entry("Dips")))

        // Gerät frei: Drücken vor die Gruppe ziehen, ohne sie zu zerreißen.
        live.move(try entry("Drücken"), before: try entry("Dips"))
        #expect(names() == ["Drücken", "Rudern", "Dips", "Curls"])
        #expect(try entry("Drücken").supersetGroup == nil)

        // Aus der Gruppe ans Ende: Rest bleibt verbunden, Einzelne verlieren ihre Gruppe.
        live.moveToEnd(try entry("Rudern"))
        #expect(names() == ["Drücken", "Dips", "Curls", "Rudern"])
        #expect(live.continuesSuperset(try entry("Dips")))
        live.moveToEnd(try entry("Dips"))
        #expect(try entry("Curls").supersetGroup == nil)
    }

    @Test func busyMachineAndReplacement() throws {
        let rows = try exercises.save(ExerciseDraft(name: "Rudern", primaryMuscles: [.lats]), to: nil)
        let pulldown = try exercises.save(ExerciseDraft(name: "Latzug", primaryMuscles: [.lats]), to: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls", primaryMuscles: [.biceps]), to: nil)
        let live = try liveWorkout()
        live.add(rows)
        live.add(curls)
        let first = try #require(live.exercises.first)

        live.postpone(first)
        #expect(live.exercises.map { $0.exercise?.name } == ["Curls", "Rudern"])
        #expect(first.skippedBecauseBusy)

        live.replace(first, with: pulldown)
        #expect(first.exercise?.name == "Latzug")
        #expect(first.setGroups.count == 1)
    }

    @Test func calibrationSuggestsNextTestWeight() throws {
        let press = try exercises.save(ExerciseDraft(name: "Schulterpresse", equipment: .machine), to: nil)
        let live = try liveWorkout()
        live.add(press)
        let entry = try #require(live.exercises.first)
        #expect(live.needsCalibration(entry))
        #expect(live.calibrationStep(for: entry) == nil)

        let group = try #require(entry.setGroups.first)
        live.apply(SetValues(weight: 20, reps: 10), to: group)
        for set in group.sets {
            set.rir = 4
        }
        live.toggleCompletion(of: group, in: entry)
        guard case .tryWeight(let weight) = live.calibrationStep(for: entry) else {
            Issue.record("Erwartet: weiterer Test-Satz")
            return
        }
        #expect(weight > 20)
    }

    @Test func smartRestUsesPlanAndExerciseType() throws {
        let squat = try exercises.save(ExerciseDraft(name: "Kniebeuge", equipment: .barbell, primaryMuscles: [.quads, .glutes]), to: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls", equipment: .dumbbell, primaryMuscles: [.biceps]), to: nil)
        let live = try liveWorkout()
        live.add(squat)
        live.add(curls)
        let policy = SmartRestPolicy()
        let squatEntry = try #require(live.exercises.first)
        let curlEntry = try #require(live.exercises.last)
        let squatGroup = try #require(squatEntry.setGroups.first)
        let curlGroup = try #require(curlEntry.setGroups.first)
        #expect(live.restSeconds(after: squatGroup, in: squatEntry, policy: policy) == 180)
        #expect(live.restSeconds(after: curlGroup, in: curlEntry, policy: policy) == 90)
    }
}

import Domain
import Foundation
import Persistence
import SwiftData
import Testing
@testable import WorkoutSession

@MainActor
struct WorkoutEditorTests {
    private let container: ModelContainer
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let body: SwiftDataBodyMeasurementRepository
    private let start = Date(timeIntervalSince1970: 1_000_000)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        workouts = SwiftDataWorkoutRepository(context: context)
        exercises = SwiftDataExerciseRepository(context: context)
        body = SwiftDataBodyMeasurementRepository(context: context)
    }

    private func editor(for workout: Workout, mode: WorkoutEditor.Mode) -> WorkoutEditor {
        WorkoutEditor(workout: workout, mode: mode, workouts: workouts, bodyMeasurements: body)
    }

    /// Loggt ein abgeschlossenes Training mit zwei Sätzen als „letztes Mal“.
    private func logPrevious(_ exercise: Exercise) throws {
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        let past = editor(for: workout, mode: .past)
        past.add(exercise)
        let entry = try #require(past.exercises.first)
        past.addSet(to: entry)
        for (index, group) in entry.setGroups.enumerated() {
            past.apply(SetValues(weight: 80, reps: 8 - index), to: group)
            past.toggleCompletion(of: group, in: entry)
        }
    }

    @Test func partnerModeAddsSecondRowThatDoesNotCount() throws {
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(try exercises.save(ExerciseDraft(name: "Kniebeugen"), to: nil))
        let entry = try #require(live.exercises.first)

        live.setPartner("  Max ")
        #expect(live.partnerName == "Max")
        let group = try #require(entry.setGroups.first)
        #expect(group.sets.count == 2)
        #expect(group.sets.last?.participant == .partner)
        #expect(group.userSets.count == 1)

        live.apply(SetValues(weight: 100, reps: 5), to: group)
        let partnerSet = try #require(group.set(for: .both, participant: .partner))
        live.update(partnerSet) { values in
            values.weight = 60
            values.reps = 8
        }
        live.toggleCompletion(of: try #require(entry.setGroups.first), in: entry)
        #expect(entry.loggedSets.count == 2)
        let counted = entry.loggedSets.filter { $0.countsTowardStatistics }
        #expect(counted.count == 1)

        live.addSet(to: entry)
        #expect(entry.setGroups.last?.sets.count == 2)

        live.setPartner(nil)
        #expect(live.partnerName == nil)
        #expect(entry.setGroups.last?.sets.count == 1)
        #expect(entry.setGroups.first?.sets.count == 2)
    }

    @Test func addingExerciseCopiesSetCountAndShowsLastTime() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        try logPrevious(bench)

        let workout = try workouts.startWorkout(at: start.addingTimeInterval(86_400), source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(bench)
        let entry = try #require(live.exercises.first)

        #expect(entry.setGroups.count == 2)
        let lastTime = live.lastPerformance(for: entry)
        #expect(lastTime.values(at: 1, side: .both) == SetValues(weight: 80, reps: 7))
        let secondSet = try #require(entry.setGroups[1].sets.first)
        #expect(live.placeholder(for: secondSet, in: entry)?.reps == 7)
    }

    @Test func completingEmptySetUsesPlaceholder() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        try logPrevious(bench)

        let workout = try workouts.startWorkout(at: start.addingTimeInterval(86_400), source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(bench)
        let entry = try #require(live.exercises.first)
        let group = try #require(entry.setGroups.first)

        live.toggleCompletion(of: group, in: entry)

        let set = try #require(group.sets.first)
        #expect(set.weight == 80)
        #expect(set.reps == 8)
        #expect(set.isCompleted)
    }

    @Test func pastModeUsesWorkoutStartAsCompletionTime() throws {
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        let past = editor(for: workout, mode: .past)
        past.add(try exercises.save(ExerciseDraft(name: "Kniebeugen"), to: nil))
        let entry = try #require(past.exercises.first)
        let group = try #require(entry.setGroups.first)
        past.apply(SetValues(weight: 100, reps: 5), to: group)
        past.toggleCompletion(of: group, in: entry)

        #expect(group.sets.first?.completedAt == start)
        #expect(workout.totals.volume == 500)
    }

    @Test func bodyweightIsSnapshottedAndBackfilled() throws {
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(try exercises.save(ExerciseDraft(name: "Dips", kind: .weightedBodyweight, equipment: .bodyweight), to: nil))
        let entry = try #require(live.exercises.first)
        let group = try #require(entry.setGroups.first)
        live.apply(SetValues(reps: 8, addedWeight: 10), to: group)
        live.toggleCompletion(of: group, in: entry)
        #expect(group.sets.first?.bodyweightSnapshot == nil)

        live.logBodyweight(80)

        #expect(group.sets.first?.bodyweightSnapshot == 80)
        #expect(live.currentBodyweight == 80)
        #expect(workout.totals.volume == 720)
    }

    @Test func unilateralExerciseGetsLeftAndRight() throws {
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(try exercises.save(ExerciseDraft(name: "Kurzhantel-Curls", isUnilateral: true), to: nil))
        let entry = try #require(live.exercises.first)
        live.addSet(to: entry)

        #expect(entry.setGroups.count == 2)
        #expect(entry.setGroups.allSatisfy { $0.sets.map(\.side) == [.left, .right] })
    }

    @Test func setTypeAndDeletion() throws {
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(try exercises.save(ExerciseDraft(name: "Kniebeugen"), to: nil))
        let entry = try #require(live.exercises.first)
        live.addSet(to: entry)
        live.setType(.warmup, for: entry.setGroups[0])
        #expect(entry.setGroups[0].type == .warmup)

        live.delete(entry.setGroups[0])
        #expect(entry.setGroups.count == 1)
        #expect(entry.setGroups[0].type == .working)
    }

    @Test func variantIsRememberedForNextWorkout() throws {
        let butterfly = try exercises.save(ExerciseDraft(name: "Butterfly"), to: nil)
        let brand = try exercises.save(VariantDraft(name: "Marke A"), to: nil, of: butterfly)
        let earlier = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        let past = editor(for: earlier, mode: .past)
        past.add(butterfly)
        past.changeVariant(of: try #require(past.exercises.first), to: brand)

        let workout = try workouts.startWorkout(at: start.addingTimeInterval(86_400), source: .live, lockerNumber: nil)
        let live = editor(for: workout, mode: .live)
        live.add(butterfly)

        #expect(live.exercises.first?.variant?.id == brand.id)
    }
}

import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct WorkoutContentTests {
    private let container: ModelContainer
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let start = Date(timeIntervalSince1970: 1_000_000)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        workouts = SwiftDataWorkoutRepository(context: container.mainContext)
        exercises = SwiftDataExerciseRepository(context: container.mainContext)
    }

    @Test func addsExercisesInOrderAndMovesThem() throws {
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: " 112 ")
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        let rows = try exercises.save(ExerciseDraft(name: "Rudern"), to: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls"), to: nil)
        try workouts.addExercise(bench, variant: nil, to: workout)
        try workouts.addExercise(rows, variant: nil, to: workout)
        let curlEntry = try workouts.addExercise(curls, variant: nil, to: workout)

        try workouts.move(curlEntry, to: 0)
        #expect(workout.orderedExercises.compactMap { $0.exercise?.name } == ["Curls", "Bankdrücken", "Rudern"])

        try workouts.remove(curlEntry)
        #expect(workout.orderedExercises.map(\.order) == [0, 1])
        #expect(workout.lockerNumber == "112")
    }

    @Test func unilateralSetsFormOneGroup() throws {
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: nil)
        let curls = try exercises.save(ExerciseDraft(name: "Curls", isUnilateral: true), to: nil)
        let entry = try workouts.addExercise(curls, variant: nil, to: workout)
        try workouts.addSet(to: entry, type: .working, sides: [.left, .right])
        try workouts.addSet(to: entry, type: .working, sides: [.left, .right])

        let groups = entry.setGroups
        #expect(groups.count == 2)
        #expect(groups[0].sets.map(\.side) == [.left, .right])
        #expect(groups[1].order == 1)
    }

    @Test func lastPerformanceIsPerVariantAndOnlyFinished() throws {
        let butterfly = try exercises.save(ExerciseDraft(name: "Butterfly"), to: nil)
        let brandA = try exercises.save(VariantDraft(name: "Marke A"), to: nil, of: butterfly)
        let brandB = try exercises.save(VariantDraft(name: "Marke B"), to: nil, of: butterfly)

        try logFinished(butterfly, variant: brandA, weight: 50, at: start)
        try logFinished(butterfly, variant: brandB, weight: 70, at: start.addingTimeInterval(86_400))
        let running = try workouts.startWorkout(at: start.addingTimeInterval(172_800), source: .live, lockerNumber: nil)

        let lastA = workouts.lastPerformance(of: butterfly, variant: brandA, before: running.startedAt)
        let lastB = workouts.lastPerformance(of: butterfly, variant: brandB, before: running.startedAt)
        #expect(lastA?.setGroups.first?.sets.first?.weight == 50)
        #expect(lastB?.setGroups.first?.sets.first?.weight == 70)
        #expect(workouts.lastPerformance(of: butterfly, variant: nil, before: running.startedAt) == nil)
    }

    @Test func pastWorkoutCanBeRescheduled() throws {
        let workout = try workouts.createPastWorkout(start: start, end: start.addingTimeInterval(3_600))
        #expect(workout.source == .manual)
        #expect(!workout.isActive)

        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        let entry = try workouts.addExercise(bench, variant: nil, to: workout)
        let set = try #require(try workouts.addSet(to: entry, type: .working, sides: [.both]).first)
        set.completedAt = start
        try workouts.reschedule(workout, start: start.addingTimeInterval(600), end: start.addingTimeInterval(4_200))

        #expect(workout.startedAt == start.addingTimeInterval(600))
        #expect(set.completedAt == start.addingTimeInterval(600))
        #expect(throws: WorkoutRepositoryError.endBeforeStart) {
            try workouts.reschedule(workout, start: start, end: start.addingTimeInterval(-1))
        }
    }

    @Test func setValuesRoundTrip() throws {
        let set = SetEntry(order: 0)
        var values = SetValues(durationSeconds: 1_200, distanceMeters: 3_000)
        values.incline = 5
        values.level = 8
        set.values = values
        #expect(set.values == values)
        #expect(set.durationSeconds == 1_200)
    }

    @Test func shortLiveSessionIsFlaggedButStillCounts() throws {
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        try logFinished(bench, variant: nil, weight: 60, at: start, duration: 120)
        try logFinished(bench, variant: nil, weight: 60, at: start.addingTimeInterval(86_400), duration: 3_600)
        let all = try container.mainContext.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))

        #expect(all.map(\.isShortSession) == [true, false])
        let allCount = all.allSatisfy(\.countsAsTraining)
        #expect(allCount)
    }

    @Test func cardioOnlySessionIsCardio() throws {
        let walk = try exercises.save(ExerciseDraft(name: "Gehen", kind: .cardio), to: nil)
        let bench = try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil)
        let workout = try workouts.startWorkout(at: start, source: .live, lockerNumber: nil)
        let entry = try workouts.addExercise(walk, variant: nil, to: workout)
        let set = try #require(try workouts.addSet(to: entry, type: .working, sides: [.both]).first)
        set.durationSeconds = 900
        set.distanceMeters = 1_150
        set.completedAt = start
        try workouts.finish(workout, at: start.addingTimeInterval(900))
        #expect(workout.isCardioSession)

        let benchEntry = try workouts.addExercise(bench, variant: nil, to: workout)
        let benchSet = try #require(try workouts.addSet(to: benchEntry, type: .working, sides: [.both]).first)
        benchSet.weight = 60
        benchSet.reps = 8
        benchSet.completedAt = start
        #expect(!workout.isCardioSession)
    }

    private func logFinished(
        _ exercise: Exercise,
        variant: ExerciseVariant?,
        weight: Double,
        at date: Date,
        duration: TimeInterval = 3_600
    ) throws {
        let workout = try workouts.startWorkout(at: date, source: .live, lockerNumber: nil)
        let entry = try workouts.addExercise(exercise, variant: variant, to: workout)
        let set = try #require(try workouts.addSet(to: entry, type: .working, sides: [.both]).first)
        set.weight = weight
        set.reps = 10
        set.completedAt = date
        try workouts.finish(workout, at: date.addingTimeInterval(duration))
    }
}

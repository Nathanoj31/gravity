import Analytics
import Domain
import Foundation
import Persistence
import StrengthEngine
import SwiftData
import Testing

@MainActor
struct WeekInReviewTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let bench: Exercise
    /// Montag, 6. Januar 2025, 18 Uhr UTC.
    private let monday = Date(timeIntervalSince1970: 1_736_186_400)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        context = container.mainContext
        bench = Exercise(name: "Bankdrücken", kind: .weightReps, equipment: .barbell)
        context.insert(bench)
        bench.muscleTargets = [
            MuscleTarget(muscle: .chest, role: .primary),
            MuscleTarget(muscle: .triceps, role: .secondary),
        ]
    }

    private func workout(dayOffset: Double, sets: [(Double, Int)]) throws {
        let start = monday.addingTimeInterval(dayOffset * 86_400)
        let workout = Workout(startedAt: start)
        workout.endedAt = start.addingTimeInterval(3_600)
        context.insert(workout)
        let entry = WorkoutExercise(order: 0)
        context.insert(entry)
        entry.exercise = bench
        workout.exercises = [entry]
        entry.sets = sets.enumerated().map { index, values in
            let set = SetEntry(order: index)
            set.weight = values.0
            set.reps = values.1
            set.completedAt = start.addingTimeInterval(Double(index) * 120)
            return set
        }
        try context.save()
    }

    @Test func weekInReviewSummarizesOneWeek() throws {
        try workout(dayOffset: 0, sets: [(80, 8), (80, 8)])
        try workout(dayOffset: 2, sets: [(85, 8)])
        try workout(dayOffset: 7, sets: [(90, 5)])
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))

        let review = try #require(analytics.weekInReview(containing: monday.addingTimeInterval(8 * 86_400), weeklyTarget: 1))
        #expect(review.stats.workouts == 1)
        #expect(review.previous.workouts == 2)
        #expect(review.dailyWorkouts == [1, 0, 0, 0, 0, 0, 0])
        #expect(review.isGoalReached)
        #expect(review.streakWeeks == 2)
        #expect(review.topMuscles.first?.muscle == .chest)
        #expect(review.topExercise?.name == "Bankdrücken")
        #expect(review.heaviestLift?.weight == 90)

        let record = try #require(review.records.first)
        #expect(record.exercise == "Bankdrücken")
        #expect(record.kinds == [.heaviestWeight])
        #expect(record.weight == 90)
        #expect(record.reps == 5)
    }

    @Test func firstWeekHasNoRecordsAndEmptyWeeksNoReview() throws {
        try workout(dayOffset: 0, sets: [(80, 8)])
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))

        let review = try #require(analytics.weekInReview(containing: monday, weeklyTarget: 3))
        #expect(review.records.isEmpty)
        #expect(!review.isGoalReached)
        #expect(analytics.weekInReview(containing: monday.addingTimeInterval(14 * 86_400), weeklyTarget: 3) == nil)
    }

    @Test func storyWeekIsLastWeekOnMondays() {
        let analytics = WorkoutAnalytics(workouts: [])
        let nextMonday = monday.addingTimeInterval(7 * 86_400)
        #expect(analytics.storyWeek(now: nextMonday).start == analytics.week(containing: monday).start)
        let sunday = monday.addingTimeInterval(6 * 86_400)
        #expect(analytics.storyWeek(now: sunday).start == analytics.week(containing: monday).start)
    }
}

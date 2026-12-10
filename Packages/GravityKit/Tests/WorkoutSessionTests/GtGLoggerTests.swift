import Domain
import Foundation
import Persistence
import SwiftData
import Testing
@testable import WorkoutSession

@MainActor
struct GtGLoggerTests {
    private let container: ModelContainer
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let body: SwiftDataBodyMeasurementRepository
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        workouts = SwiftDataWorkoutRepository(context: context)
        exercises = SwiftDataExerciseRepository(context: context)
        body = SwiftDataBodyMeasurementRepository(context: context)
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func logger(_ settings: GtGSettings) -> GtGLogger {
        GtGLogger(
            context: container.mainContext,
            workouts: workouts,
            exercises: exercises,
            bodyMeasurements: body,
            calendar: calendar,
            settings: { settings }
        )
    }

    @Test func setsOfOneDayGoIntoOneGtGWorkout() throws {
        let pullUp = try exercises.createExercise(name: "Klimmzüge", kind: .bodyweight, equipment: .bodyweight, isUnilateral: false)
        _ = try body.add(.bodyWeight, value: 80, at: date(9, 8))
        let logger = logger(GtGSettings(exerciseID: pullUp.id, setsPerDay: 3, repsPerSet: 5))

        try logger.logSet(at: date(10, 10))
        let progress = try logger.logSet(at: date(10, 13))

        #expect(progress.done == 2)
        #expect(progress.totalReps == 10)
        let all = try container.mainContext.fetch(GravityQueries.finishedWorkouts)
        #expect(all.count == 1)
        let workout = try #require(all.first)
        #expect(workout.trainingKind == .gtg)
        #expect(!workout.countsAsTraining)
        #expect(workout.startedAt == date(10, 10))
        #expect(workout.endedAt == date(10, 13))
        #expect(workout.loggedSets.count == 2)
        #expect(workout.orderedExercises.first?.sets?.first?.bodyweightSnapshot == 80)
    }

    @Test func nextDayStartsANewWorkout() throws {
        let pullUp = try exercises.createExercise(name: "Klimmzüge", kind: .bodyweight, equipment: .bodyweight, isUnilateral: false)
        let logger = logger(GtGSettings(exerciseID: pullUp.id))
        try logger.logSet(at: date(9, 19))
        let today = try logger.logSet(at: date(10, 10))
        #expect(today.done == 1)
        #expect(try container.mainContext.fetch(GravityQueries.finishedWorkouts).count == 2)
    }

    @Test func undoRemovesLastSetAndEmptyWorkout() throws {
        let pullUp = try exercises.createExercise(name: "Klimmzüge", kind: .bodyweight, equipment: .bodyweight, isUnilateral: false)
        let logger = logger(GtGSettings(exerciseID: pullUp.id))
        try logger.logSet(at: date(10, 10))
        try logger.logSet(at: date(10, 13))

        var progress = try logger.undoLastSet(on: date(10, 14))
        #expect(progress.setTimes == [date(10, 10)])
        progress = try logger.undoLastSet(on: date(10, 14))
        #expect(progress.done == 0)
        #expect(try container.mainContext.fetch(GravityQueries.finishedWorkouts).isEmpty)
    }

    @Test func findsExerciseByNameWithoutID() throws {
        _ = try exercises.createExercise(name: "Klimmzüge", kind: .bodyweight, equipment: .bodyweight, isUnilateral: false)
        let progress = try logger(GtGSettings()).logSet(at: date(10, 10))
        #expect(progress.done == 1)
    }

    @Test func missingExerciseThrows() {
        #expect(throws: GtGLogger.LogError.exerciseMissing) {
            try logger(GtGSettings(exerciseName: "Gibt es nicht")).logSet(at: date(10, 10))
        }
    }
}

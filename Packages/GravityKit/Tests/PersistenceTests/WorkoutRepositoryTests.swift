import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct WorkoutRepositoryTests {
    private let container: ModelContainer
    private let repository: SwiftDataWorkoutRepository

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        repository = SwiftDataWorkoutRepository(context: container.mainContext)
    }

    @Test func startedWorkoutIsActiveUntilFinished() throws {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let workout = try repository.startWorkout(at: start, source: .live, lockerNumber: "112")

        #expect(try repository.activeWorkout()?.id == workout.id)
        #expect(workout.lockerNumber == "112")

        try repository.finish(workout, at: start.addingTimeInterval(3_600))

        #expect(try repository.activeWorkout() == nil)
        #expect(try repository.recentWorkouts(limit: 10).map(\.id) == [workout.id])
    }

    @Test func onlyOneWorkoutCanBeActive() throws {
        _ = try repository.startWorkout(at: .now, source: .live, lockerNumber: nil)

        #expect(throws: WorkoutRepositoryError.workoutAlreadyActive) {
            try repository.startWorkout(at: .now, source: .live, lockerNumber: nil)
        }
    }

    @Test func cannotFinishBeforeStart() throws {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let workout = try repository.startWorkout(at: start, source: .manual, lockerNumber: nil)

        #expect(throws: WorkoutRepositoryError.endBeforeStart) {
            try repository.finish(workout, at: start.addingTimeInterval(-60))
        }
    }

    @Test func recentWorkoutsAreNewestFirstAndLimited() throws {
        let base = Date(timeIntervalSince1970: 1_000_000)
        for day in 0..<3 {
            let start = base.addingTimeInterval(Double(day) * 86_400)
            let workout = try repository.startWorkout(at: start, source: .manual, lockerNumber: nil)
            try repository.finish(workout, at: start.addingTimeInterval(3_600))
        }

        let recent = try repository.recentWorkouts(limit: 2)
        #expect(recent.map(\.startedAt) == [base.addingTimeInterval(172_800), base.addingTimeInterval(86_400)])
    }

    @Test func setsAreSavedWithWorkout() throws {
        let workout = try repository.startWorkout(at: .now, source: .live, lockerNumber: nil)
        let entry = WorkoutExercise(order: 0)
        let set = SetEntry(order: 0, type: .warmup)
        set.side = .left
        entry.sets = [set]
        workout.exercises = [entry]
        try container.mainContext.save()

        let stored = try #require(try container.mainContext.fetch(FetchDescriptor<SetEntry>()).first)
        #expect(stored.type == .warmup)
        #expect(stored.side == .left)
        #expect(stored.participant == .user)

        try repository.delete(workout)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SetEntry>()) == 0)
    }
}

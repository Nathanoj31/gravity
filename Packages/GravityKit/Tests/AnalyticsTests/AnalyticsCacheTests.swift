import Analytics
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct AnalyticsCacheTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let revision = WorkoutHistoryRevision()
    private let cache: AnalyticsCache

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        context = container.mainContext
        cache = AnalyticsCache(revision: revision)
    }

    private func finishedWorkout(startedAt start: Date) throws -> Workout {
        let workout = Workout(startedAt: start)
        workout.endedAt = start.addingTimeInterval(3_600)
        context.insert(workout)
        try context.save()
        return workout
    }

    @Test func reusesResultWhileNothingChanges() throws {
        let workouts = [try finishedWorkout(startedAt: .now.addingTimeInterval(-86_400))]
        var computations = 0
        let make: ([Workout]) -> Int = { list in
            computations += 1
            return list.count
        }

        #expect(cache.value("test", for: workouts, make: make) == 1)
        #expect(cache.value("test", for: workouts, make: make) == 1)
        #expect(computations == 1)
    }

    @Test func recomputesWhenListOrRevisionChanges() throws {
        let first = try finishedWorkout(startedAt: .now.addingTimeInterval(-2 * 86_400))
        var computations = 0
        let make: ([Workout]) -> Int = { list in
            computations += 1
            return list.count
        }

        _ = cache.value("test", for: [first], make: make)
        let second = try finishedWorkout(startedAt: .now.addingTimeInterval(-86_400))
        #expect(cache.value("test", for: [second, first], make: make) == 2)
        #expect(computations == 2)

        // Ende verschoben (z. B. nachträglich bearbeitet): neuer Fingerabdruck.
        first.endedAt = first.startedAt.addingTimeInterval(1_800)
        _ = cache.value("test", for: [second, first], make: make)
        #expect(computations == 3)

        // Geänderte Sätze sieht nur die Revision.
        revision.invalidate()
        _ = cache.value("test", for: [second, first], make: make)
        #expect(computations == 4)
    }

    @Test func keepsSeparateEntriesPerKey() throws {
        let workouts = [try finishedWorkout(startedAt: .now.addingTimeInterval(-86_400))]
        #expect(cache.value("a", for: workouts) { _ in "A" } == "A")
        #expect(cache.value("b", for: workouts) { _ in "B" } == "B")
        #expect(cache.value("a", for: workouts) { _ in "neu" } == "A")
    }
}

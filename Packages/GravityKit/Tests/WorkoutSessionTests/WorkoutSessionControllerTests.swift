import Domain
import Foundation
import NotificationService
import Persistence
import SwiftData
import Testing
@testable import WorkoutSession

@MainActor
struct WorkoutSessionControllerTests {
    private let container: ModelContainer
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let body: SwiftDataBodyMeasurementRepository
    private let notifications = PreviewNotificationScheduler()
    private let restStore = InMemoryRestTimerStore()
    private let clock = TestClock()

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        workouts = SwiftDataWorkoutRepository(context: context)
        exercises = SwiftDataExerciseRepository(context: context)
        body = SwiftDataBodyMeasurementRepository(context: context)
    }

    private func makeController() -> WorkoutSessionController {
        WorkoutSessionController(
            workouts: workouts,
            bodyMeasurements: body,
            notifications: notifications,
            restStore: restStore
        ) { [clock] in clock.now }
    }

    @Test func completingASetStartsRestTimerAndNotification() throws {
        let controller = makeController()
        let editor = try controller.start(lockerNumber: "7")
        editor.add(try exercises.save(ExerciseDraft(name: "Bankdrücken", restSeconds: 180), to: nil))
        let entry = try #require(editor.exercises.first)
        // Ein zweiter Satz, sonst wäre der erste der letzte und es gäbe keine Pause.
        editor.addSet(to: entry)
        let group = try #require(entry.setGroups.first)
        editor.update(try #require(group.sets.first)) { values in
            values.weight = 80
            values.reps = 8
        }

        editor.toggleCompletion(of: group, in: entry)

        let timer = try #require(controller.restTimer)
        #expect(timer.endsAt == clock.now.addingTimeInterval(180))
        #expect(notifications.scheduledRestEnd == timer.endsAt)
        #expect(restStore.load()?.timer == timer)
        #expect(editor.completedSetCount == 1)
        #expect(entry.setGroups.first?.isCompleted == true)
    }

    @Test func completeNextSetFinishesFirstOpenSetAndStartsRest() throws {
        let controller = makeController()
        let editor = try controller.start(lockerNumber: nil)
        editor.add(try exercises.save(ExerciseDraft(name: "Rudern", restSeconds: 90), to: nil))
        let entry = try #require(editor.exercises.first)
        editor.addSet(to: entry)
        let openBefore = entry.setGroups.filter { !$0.isCompleted }.count
        editor.update(try #require(entry.setGroups.first?.sets.first)) { values in
            values.weight = 60
            values.reps = 10
        }

        controller.completeNextSet()

        #expect(entry.setGroups.first?.isCompleted == true)
        #expect(entry.setGroups.filter { !$0.isCompleted }.count == openBefore - 1)
        #expect(controller.restTimer != nil)
        controller.skipRest()
        #expect(controller.restTimer == nil)
    }

    @Test func supersetSkipsRestUntilLastExercise() throws {
        let controller = makeController()
        let editor = try controller.start(lockerNumber: nil)
        editor.add(try exercises.save(ExerciseDraft(name: "Curls"), to: nil))
        editor.add(try exercises.save(ExerciseDraft(name: "Trizepsdrücken"), to: nil))
        let first = editor.exercises[0]
        let second = editor.exercises[1]
        editor.addSet(to: second)
        editor.toggleSuperset(first)
        #expect(editor.continuesSuperset(first))

        editor.toggleCompletion(of: try #require(first.setGroups.first), in: first)
        #expect(controller.restTimer == nil)

        editor.toggleCompletion(of: try #require(second.setGroups.first), in: second)
        #expect(controller.restTimer != nil)

        editor.toggleSuperset(first)
        #expect(first.supersetGroup == nil && second.supersetGroup == nil)
    }

    @Test func lastSetStartsNoRestAndSuggestsFinishing() throws {
        let controller = makeController()
        let editor = try controller.start(lockerNumber: nil)
        editor.add(try exercises.save(ExerciseDraft(name: "Bankdrücken", restSeconds: 120), to: nil))
        let entry = try #require(editor.exercises.first)
        editor.addSet(to: entry)
        editor.addSet(to: entry)
        editor.setType(.warmup, for: try #require(entry.setGroups.last))

        editor.apply(SetValues(weight: 80, reps: 8), to: try #require(entry.setGroups.first { $0.type != .warmup }))
        editor.toggleCompletion(of: try #require(entry.setGroups.first { $0.type != .warmup }), in: entry)
        #expect(controller.restTimer != nil)
        #expect(editor.allSetsDoneCount == 0)
        controller.skipRest()

        // Offene Aufwärmsätze zählen nicht: Der letzte Arbeitssatz beendet die Einheit.
        let last = try #require(entry.setGroups.first { $0.type != .warmup && !$0.isCompleted })
        editor.toggleCompletion(of: last, in: entry)
        #expect(editor.isEverythingDone)
        #expect(editor.allSetsDoneCount == 1)
        #expect(controller.restTimer == nil)
    }

    @Test func endingRestCountsAndRequestsInputForNextSet() throws {
        let controller = makeController()
        let editor = try controller.start(lockerNumber: nil)
        editor.add(try exercises.save(ExerciseDraft(name: "Rudern", restSeconds: 90), to: nil))
        let entry = try #require(editor.exercises.first)
        editor.addSet(to: entry)
        controller.skipRest()
        #expect(controller.restEndedCount == 0)

        editor.apply(SetValues(weight: 60, reps: 10), to: try #require(entry.setGroups.first))
        editor.toggleCompletion(of: try #require(entry.setGroups.first), in: entry)
        controller.skipRest()
        #expect(controller.restEndedCount == 1)

        editor.requestInputForNextSet()
        let request = try #require(editor.inputRequest)
        #expect(request.entryID == entry.id)
        #expect(request.order == entry.setGroups.last?.order)
    }

    @Test func resumesWorkoutAndRestTimerAfterRestart() throws {
        let first = makeController()
        let editor = try first.start(lockerNumber: nil)
        editor.add(try exercises.save(ExerciseDraft(name: "Kniebeugen"), to: nil))
        first.startRest(seconds: 120)
        clock.advance(by: 30)

        let restarted = makeController()
        restarted.resume()

        #expect(restarted.editor?.workout.id == editor.workout.id)
        #expect(restarted.restTimer?.remaining(at: clock.now) == 90)
        #expect(restarted.editor?.exercises.count == 1)
    }

    @Test func expiredRestTimerIsDroppedOnResume() throws {
        let first = makeController()
        try first.start(lockerNumber: nil)
        first.startRest(seconds: 60)
        clock.advance(by: 120)

        let restarted = makeController()
        restarted.resume()

        #expect(restarted.isActive)
        #expect(restarted.restTimer == nil)
        #expect(restStore.load() == nil)
    }

    @Test func adjustingAndSkippingRest() throws {
        let controller = makeController()
        try controller.start(lockerNumber: nil)
        controller.startRest(seconds: 90)
        controller.adjustRest(by: 15)
        #expect(controller.restTimer?.duration == 105)
        #expect(notifications.scheduledRestEnd == controller.restTimer?.endsAt)

        controller.skipRest()
        #expect(controller.restTimer == nil)
        #expect(notifications.scheduledRestEnd == nil)
    }

    @Test func finishReturnsSummaryAndEndsSession() throws {
        let controller = makeController()
        let editor = try controller.start(lockerNumber: nil)
        editor.add(try exercises.save(ExerciseDraft(name: "Bankdrücken"), to: nil))
        let entry = try #require(editor.exercises.first)
        let group = try #require(entry.setGroups.first)
        editor.apply(SetValues(weight: 100, reps: 5), to: group)
        editor.toggleCompletion(of: group, in: entry)
        clock.advance(by: 1_800)

        let summary = try #require(try controller.finish())

        #expect(summary.duration == 1_800)
        #expect(summary.exerciseCount == 1)
        #expect(summary.totals.volume == 500)
        #expect(!controller.isActive)
        #expect(controller.restTimer == nil)
        #expect(try workouts.recentWorkouts(limit: 5).count == 1)
    }

    @Test func discardDeletesWorkout() throws {
        let controller = makeController()
        try controller.start(lockerNumber: nil)
        try controller.discard()

        #expect(!controller.isActive)
        #expect(try workouts.activeWorkout() == nil)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Workout>()) == 0)
    }
}

/// Steuerbare Uhr für Tests.
@MainActor
final class TestClock {
    private(set) var now = Date(timeIntervalSince1970: 1_000_000)

    func advance(by seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
    }
}

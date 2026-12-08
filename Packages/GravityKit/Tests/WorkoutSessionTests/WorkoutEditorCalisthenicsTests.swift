import Domain
import Foundation
import Persistence
import SwiftData
import Testing
@testable import WorkoutSession

/// Griff, Band, Weste und Halte-Timer im Training (CA-02, CA-04, CA-06, CA-07).
@MainActor
struct WorkoutEditorCalisthenicsTests {
    private let container: ModelContainer
    private let workouts: SwiftDataWorkoutRepository
    private let exercises: SwiftDataExerciseRepository
    private let body: SwiftDataBodyMeasurementRepository

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let context = container.mainContext
        workouts = SwiftDataWorkoutRepository(context: context)
        exercises = SwiftDataExerciseRepository(context: context)
        body = SwiftDataBodyMeasurementRepository(context: context)
    }

    private func makeLive(_ kind: ExerciseKind, name: String = "Klimmzüge") throws -> (WorkoutEditor, WorkoutExercise) {
        let exercise = try exercises.save(ExerciseDraft(name: name, kind: kind, equipment: .bodyweight), to: nil)
        let workout = try workouts.startWorkout(at: .now, source: .live, lockerNumber: nil)
        let editor = WorkoutEditor(workout: workout, mode: .live, workouts: workouts, bodyMeasurements: body)
        _ = try body.add(.bodyWeight, value: 80, at: .now.addingTimeInterval(-60))
        editor.add(exercise)
        return (editor, try #require(editor.exercises.first))
    }

    @Test func gripAndBandApplyToOpenSetsAndNewSets() throws {
        let (editor, entry) = try makeLive(.bodyweight)
        editor.setGrip(.wide, for: entry)
        editor.setBand(.red, for: entry)
        editor.addSet(to: entry)
        let sets = entry.setGroups.flatMap(\.userSets)
        #expect(sets.count == 2)
        #expect(sets.allSatisfy { $0.technique.grip == .wide && $0.technique.band == .red })
        #expect(sets.allSatisfy { $0.assistWeight == ResistanceBand.red.assistKilograms })

        editor.setBand(nil, for: entry)
        #expect(entry.setGroups.flatMap(\.userSets).allSatisfy { $0.assistWeight == nil && $0.technique.band == nil })
    }

    @Test func vestCountsIntoBodyweightVolume() throws {
        let (editor, entry) = try makeLive(.bodyweight, name: "Liegestütze")
        editor.putOn(WornLoad(kind: .vest, kilograms: 10))
        let group = try #require(entry.setGroups.first)
        let first = try #require(group.userSets.first)
        editor.update(first) { $0.reps = 10 }
        editor.toggleCompletion(of: group, in: entry)
        let set = try #require(entry.loggedSets.first)
        #expect(set.values.addedWeight == 10)
        #expect(set.technique.wornLoad == .vest)
        #expect(editor.workout.totals.volume == 900)

        editor.putOn(nil)
        editor.addSet(to: entry)
        let open = try #require(entry.setGroups.last?.userSets.first)
        #expect(open.addedWeight == nil)
        #expect(open.technique.wornLoad == nil)
    }

    @Test func holdTimerSavesTimeAndCompletesSet() throws {
        let (editor, entry) = try makeLive(.duration, name: "L-Sit")
        let group = try #require(entry.setGroups.first)
        editor.completeHold(group, seconds: 14.6, in: entry)
        let set = try #require(entry.setGroups.first?.userSets.first)
        #expect(set.durationSeconds == 15)
        #expect(set.isCompleted)
    }
}

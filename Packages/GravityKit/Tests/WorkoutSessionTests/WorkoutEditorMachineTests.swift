import Domain
import Foundation
import Persistence
import SwiftData
import Testing
@testable import WorkoutSession

/// Geräte-Einstellungen und Scheiben im Training (EX-12, WO-05).
@MainActor
struct WorkoutEditorMachineTests {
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

    private func makeLive(_ draft: ExerciseDraft) throws -> (WorkoutEditor, WorkoutExercise) {
        let exercise = try exercises.save(draft, to: nil)
        let workout = try workouts.startWorkout(at: .now, source: .live, lockerNumber: nil)
        let editor = WorkoutEditor(workout: workout, mode: .live, workouts: workouts, bodyMeasurements: body)
        editor.add(exercise)
        return (editor, try #require(editor.exercises.first))
    }

    @Test func settingsAreSavedPerVariantOrExercise() throws {
        let (editor, entry) = try makeLive(ExerciseDraft(name: "Beinpresse", equipment: .machine))
        let settings = MachineSettings(items: [.init(name: "Sitz", value: "4")])
        editor.setMachineSettings(settings, for: entry)
        #expect(editor.machineSettings(for: entry).summary == "Sitz 4")
        #expect(entry.exercise?.machineSettingsRaw != nil)

        let exercise = try #require(entry.exercise)
        let variant = try exercises.save(VariantDraft(name: "Marke A"), to: nil, of: exercise)
        editor.changeVariant(of: entry, to: variant)
        #expect(editor.machineSettings(for: entry).isEmpty)
        editor.setMachineSettings(MachineSettings(items: [.init(name: "Lehne", value: "2")]), for: entry)
        #expect(variant.machineSettingsRaw != nil)
        #expect(MachineSettings(storage: exercise.machineSettingsRaw).summary == "Sitz 4")
    }

    @Test func barbellShowsPlatesForTheWeight() throws {
        let (editor, entry) = try makeLive(ExerciseDraft(name: "Kniebeuge", equipment: .barbell))
        let plates = try #require(editor.plateLoad(for: entry, weight: 70))
        #expect(plates.platesPerSide == [25])
        #expect(editor.plateLoad(for: entry, weight: 20) == nil)
        #expect(editor.plateLoad(for: entry, weight: nil) == nil)
    }

    @Test func upcomingSetCarriesValuesAndSettings() throws {
        let (editor, entry) = try makeLive(ExerciseDraft(name: "Beinpresse", equipment: .machine))
        editor.setMachineSettings(MachineSettings(items: [.init(name: "Sitz", value: "4")]), for: entry)
        let group = try #require(entry.setGroups.first)
        editor.apply(SetValues(weight: 80, reps: 10), to: group)
        let upcoming = try #require(editor.upcomingSet())
        #expect(upcoming.entry.id == entry.id)
        #expect(upcoming.values?.weight == 80)
        #expect(upcoming.machineSettings.summary == "Sitz 4")
        #expect(upcoming.plates == nil)
    }

    @Test func quickButtonEntersValuesAndCompletes() throws {
        let (editor, entry) = try makeLive(ExerciseDraft(name: "Beinpresse", equipment: .machine))
        editor.addSet(to: entry)
        let first = try #require(entry.setGroups.first)
        editor.complete(first, in: entry, with: SetValues(weight: 80, reps: 10))
        let done = try #require(entry.setGroups.first)
        #expect(done.isCompleted)
        #expect(done.sets.first?.weight == 80)

        // „Wie angezeigt“: der zweite Satz übernimmt den vorherigen als Platzhalter.
        let second = try #require(entry.setGroups.dropFirst().first)
        editor.complete(second, in: entry, with: nil)
        let secondDone = try #require(entry.setGroups.dropFirst().first)
        #expect(secondDone.isCompleted)
        #expect(secondDone.sets.first?.reps == 10)
    }
}

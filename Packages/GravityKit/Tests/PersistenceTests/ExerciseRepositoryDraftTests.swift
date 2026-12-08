import Domain
import Persistence
import SwiftData
import Testing

@MainActor
struct ExerciseRepositoryDraftTests {
    private let container: ModelContainer
    private let repository: SwiftDataExerciseRepository

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        repository = SwiftDataExerciseRepository(context: container.mainContext)
    }

    @Test func savesDraftWithMuscles() throws {
        let draft = ExerciseDraft(
            name: "Dips",
            kind: .weightedBodyweight,
            equipment: .bodyweight,
            primaryMuscles: [.chest, .triceps],
            secondaryMuscles: [.frontDelts, .chest],
            restSeconds: 150
        )
        let exercise = try repository.save(draft, to: nil)

        #expect(exercise.muscles(.primary) == [.chest, .triceps])
        #expect(exercise.muscles(.secondary) == [.frontDelts])
        #expect(exercise.defaultRestSeconds == 150)
        #expect(exercise.draft.kind == .weightedBodyweight)
    }

    @Test func updatingReplacesMuscles() throws {
        let exercise = try repository.save(ExerciseDraft(name: "Rudern", primaryMuscles: [.lats]), to: nil)
        var draft = exercise.draft
        draft.name = "Kabelrudern"
        draft.primaryMuscles = [.upperBack]
        try repository.save(draft, to: exercise)

        #expect(exercise.name == "Kabelrudern")
        #expect(exercise.muscles(.primary) == [.upperBack])
        #expect(try container.mainContext.fetchCount(FetchDescriptor<MuscleTarget>()) == 1)
    }

    @Test func favoritesAndVariants() throws {
        let exercise = try repository.save(ExerciseDraft(name: "Butterfly", equipment: .machine), to: nil)
        try repository.setFavorite(true, for: exercise)
        let brandA = try repository.save(VariantDraft(name: "Marke A", weightStep: 5), to: nil, of: exercise)
        let brandB = try repository.save(VariantDraft(name: "Marke B"), to: nil, of: exercise)
        try repository.setArchived(true, for: brandB)

        #expect(exercise.isFavorite)
        #expect(exercise.activeVariants.map(\.name) == ["Marke A"])
        #expect(exercise.weightStep(for: brandA) == 5)
        #expect(exercise.weightStep(for: nil) == Equipment.machine.defaultWeightStep)
    }

    @Test func rejectsInvalidVariant() throws {
        let exercise = try repository.save(ExerciseDraft(name: "Butterfly"), to: nil)
        #expect(throws: ExerciseRepositoryError.invalidVariant) {
            try repository.save(VariantDraft(name: " "), to: nil, of: exercise)
        }
    }

    @Test func notesForVariantAndGeneral() throws {
        let exercise = try repository.save(ExerciseDraft(name: "Beinpresse"), to: nil)
        let machine = try repository.save(VariantDraft(name: "Gym 80"), to: nil, of: exercise)
        let other = try repository.save(VariantDraft(name: "Technogym"), to: nil, of: exercise)
        try repository.saveNote("Füße schulterbreit", to: nil, of: exercise, variant: nil)
        try repository.saveNote("Sitz Stufe 4", to: nil, of: exercise, variant: machine)

        #expect(exercise.notes(for: machine).count == 2)
        #expect(exercise.notes(for: other).map(\.text) == ["Füße schulterbreit"])
        #expect(throws: ExerciseRepositoryError.emptyNote) {
            try repository.saveNote("  ", to: nil, of: exercise, variant: nil)
        }
    }

    @Test func seedingIsIdempotentAndSkipsExistingNames() throws {
        try repository.createExercise(name: "bankdrücken", kind: .weightReps, equipment: .barbell, isUnilateral: false)
        let drafts = [
            ExerciseDraft(name: "Bankdrücken", primaryMuscles: [.chest]),
            ExerciseDraft(name: "Kniebeugen", primaryMuscles: [.quads]),
        ]

        #expect(try repository.seedBuiltInExercises(drafts) == 1)
        #expect(try repository.seedBuiltInExercises(drafts) == 0)
        let all = try repository.exercises(includeArchived: true)
        #expect(all.count == 2)
        #expect(all.first { $0.name == "Kniebeugen" }?.isBuiltIn == true)
    }

    @Test func seedsWholeCatalog() throws {
        let count = try repository.seedBuiltInExercises(BuiltInExerciseCatalog.all)
        #expect(count == BuiltInExerciseCatalog.all.count)
    }
}

@MainActor
struct SkillStageLinkTests {
    @Test func linksExistingExercisesOnlyOnce() throws {
        let container = try GravityModelContainer.make(.inMemory)
        let repository = SwiftDataExerciseRepository(context: container.mainContext)
        let pullUps = try repository.save(ExerciseDraft(name: "Klimmzüge", kind: .weightedBodyweight, equipment: .bodyweight), to: nil)
        let custom = try repository.save(ExerciseDraft(name: "Tuck Planche", kind: .duration, equipment: .bodyweight), to: nil)
        custom.skillStageRaw = "eigene.stufe"

        let linked = try repository.linkSkillStages(["klimmzüge": "pullup.full", "Tuck Planche": "planche.tuck"])
        #expect(linked == 1)
        #expect(pullUps.skillStageRaw == "pullup.full")
        #expect(custom.skillStageRaw == "eigene.stufe")
    }
}

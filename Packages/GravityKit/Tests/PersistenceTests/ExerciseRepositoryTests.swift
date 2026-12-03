import Domain
import Persistence
import SwiftData
import Testing

@MainActor
struct ExerciseRepositoryTests {
    private let container: ModelContainer
    private let repository: SwiftDataExerciseRepository

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        repository = SwiftDataExerciseRepository(context: container.mainContext)
    }

    @Test func createsAndFindsExercise() throws {
        let created = try repository.createExercise(
            name: "  Bankdrücken ",
            kind: .weightReps,
            equipment: .barbell,
            isUnilateral: false
        )

        #expect(created.name == "Bankdrücken")
        let found = try repository.exercise(withID: created.id)
        #expect(found?.id == created.id)
        #expect(found?.equipment == .barbell)
    }

    @Test func rejectsEmptyName() {
        #expect(throws: ExerciseRepositoryError.emptyName) {
            try repository.createExercise(name: "   ", kind: .weightReps, equipment: .barbell, isUnilateral: false)
        }
    }

    @Test func sortsByNameAndHidesArchived() throws {
        try repository.createExercise(name: "Kniebeuge", kind: .weightReps, equipment: .barbell, isUnilateral: false)
        let curl = try repository.createExercise(name: "Bizepscurl", kind: .weightReps, equipment: .dumbbell, isUnilateral: true)
        let rows = try repository.createExercise(name: "Rudern", kind: .weightReps, equipment: .cable, isUnilateral: false)

        try repository.setArchived(true, for: rows)

        #expect(try repository.exercises(includeArchived: false).map(\.name) == ["Bizepscurl", "Kniebeuge"])
        #expect(try repository.exercises(includeArchived: true).count == 3)
        #expect(curl.isUnilateral)
    }

    @Test func deletingExerciseRemovesItsVariants() throws {
        let exercise = try repository.createExercise(name: "Butterfly", kind: .weightReps, equipment: .machine, isUnilateral: false)
        exercise.variants = [ExerciseVariant(name: "Marke A"), ExerciseVariant(name: "Marke B")]
        try container.mainContext.save()
        #expect(try container.mainContext.fetchCount(FetchDescriptor<ExerciseVariant>()) == 2)

        try repository.delete(exercise)

        #expect(try container.mainContext.fetchCount(FetchDescriptor<ExerciseVariant>()) == 0)
    }
}

import Domain
import Foundation
import SwiftData

/// Lesen und Schreiben von Übungen. Features kennen nur dieses Protokoll.
@MainActor
public protocol ExerciseRepository: AnyObject {
    /// Alle Übungen, alphabetisch sortiert.
    func exercises(includeArchived: Bool) throws -> [Exercise]
    func exercise(withID id: UUID) throws -> Exercise?
    @discardableResult
    func createExercise(
        name: String,
        kind: ExerciseKind,
        equipment: Equipment,
        isUnilateral: Bool
    ) throws -> Exercise
    func setArchived(_ isArchived: Bool, for exercise: Exercise) throws
    func delete(_ exercise: Exercise) throws
}

public enum ExerciseRepositoryError: Error, Equatable {
    case emptyName
}

@MainActor
public final class SwiftDataExerciseRepository: ExerciseRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func exercises(includeArchived: Bool) throws -> [Exercise] {
        var descriptor = FetchDescriptor<Exercise>(sortBy: [SortDescriptor(\.name)])
        if !includeArchived {
            descriptor.predicate = #Predicate<Exercise> { $0.isArchived == false }
        }
        return try context.fetch(descriptor)
    }

    public func exercise(withID id: UUID) throws -> Exercise? {
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate<Exercise> { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    @discardableResult
    public func createExercise(
        name: String,
        kind: ExerciseKind,
        equipment: Equipment,
        isUnilateral: Bool
    ) throws -> Exercise {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw ExerciseRepositoryError.emptyName }

        let exercise = Exercise(name: trimmedName, kind: kind, equipment: equipment, isUnilateral: isUnilateral)
        context.insert(exercise)
        try context.save()
        return exercise
    }

    public func setArchived(_ isArchived: Bool, for exercise: Exercise) throws {
        exercise.isArchived = isArchived
        try context.save()
    }

    public func delete(_ exercise: Exercise) throws {
        context.delete(exercise)
        try context.save()
    }
}

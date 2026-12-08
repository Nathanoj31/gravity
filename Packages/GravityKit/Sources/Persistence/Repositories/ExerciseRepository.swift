import Domain
import Foundation
import SwiftData

/// Lesen und Schreiben von Übungen, Geräte-Varianten und Notizen (EX-01 bis EX-08).
/// Features kennen nur dieses Protokoll.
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
    /// Legt eine Übung an (`exercise == nil`) oder übernimmt den Entwurf in eine bestehende.
    @discardableResult
    func save(_ draft: ExerciseDraft, to exercise: Exercise?) throws -> Exercise
    func setFavorite(_ isFavorite: Bool, for exercise: Exercise) throws
    func setArchived(_ isArchived: Bool, for exercise: Exercise) throws
    func delete(_ exercise: Exercise) throws

    /// Legt eine Geräte-Variante an (`variant == nil`) oder ändert eine bestehende (EX-05, EX-07).
    @discardableResult
    func save(_ draft: VariantDraft, to variant: ExerciseVariant?, of exercise: Exercise) throws -> ExerciseVariant
    func setArchived(_ isArchived: Bool, for variant: ExerciseVariant) throws

    /// Legt eine Notiz an (`note == nil`) oder ändert ihren Text (EX-08).
    @discardableResult
    func saveNote(_ text: String, to note: ExerciseNote?, of exercise: Exercise, variant: ExerciseVariant?) throws -> ExerciseNote
    func delete(_ note: ExerciseNote) throws

    /// Hinterlegt `alternative` als Ersatz für `exercise` (EX-10).
    func addAlternative(_ alternative: Exercise, to exercise: Exercise) throws
    func removeAlternative(_ alternative: Exercise, from exercise: Exercise) throws

    /// Legt fehlende Übungen der Grundliste an (EX-02). Bestehende Namen werden übersprungen.
    /// - Returns: Anzahl neu angelegter Übungen.
    @discardableResult
    func seedBuiltInExercises(_ drafts: [ExerciseDraft]) throws -> Int
    /// Verknüpft Übungen per Name mit Skill-Stufen (Name → `SkillStage.id`, CA-01).
    /// Eine bereits gesetzte Stufe bleibt unverändert. Gibt die Zahl neu verknüpfter Übungen zurück.
    @discardableResult
    func linkSkillStages(_ stages: [String: String]) throws -> Int
}

public enum ExerciseRepositoryError: Error, Equatable {
    case emptyName
    case invalidVariant
    case emptyNote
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
        try save(ExerciseDraft(name: name, kind: kind, equipment: equipment, isUnilateral: isUnilateral), to: nil)
    }

    @discardableResult
    public func save(_ draft: ExerciseDraft, to exercise: Exercise?) throws -> Exercise {
        guard draft.isValid else { throw ExerciseRepositoryError.emptyName }

        let target = exercise ?? Exercise(name: draft.trimmedName)
        if exercise == nil {
            context.insert(target)
        }
        apply(draft, to: target)
        try context.save()
        return target
    }

    public func setFavorite(_ isFavorite: Bool, for exercise: Exercise) throws {
        exercise.isFavorite = isFavorite
        try context.save()
    }

    public func setArchived(_ isArchived: Bool, for exercise: Exercise) throws {
        exercise.isArchived = isArchived
        try context.save()
    }

    public func delete(_ exercise: Exercise) throws {
        context.delete(exercise)
        try context.save()
    }

    @discardableResult
    public func seedBuiltInExercises(_ drafts: [ExerciseDraft]) throws -> Int {
        let existing = Set(try exercises(includeArchived: true).map { TextSearch.normalized($0.name) })
        let missing = drafts.filter { !existing.contains(TextSearch.normalized($0.trimmedName)) }
        for draft in missing {
            let exercise = Exercise(name: draft.trimmedName)
            exercise.isBuiltIn = true
            context.insert(exercise)
            apply(draft, to: exercise)
        }
        try context.save()
        return missing.count
    }

    @discardableResult
    public func linkSkillStages(_ stages: [String: String]) throws -> Int {
        let byName = Dictionary(stages.map { (TextSearch.normalized($0.key), $0.value) }) { first, _ in first }
        var linked = 0
        for exercise in try exercises(includeArchived: true) where exercise.skillStageRaw == nil {
            guard let stage = byName[TextSearch.normalized(exercise.name)] else { continue }
            exercise.skillStageRaw = stage
            linked += 1
        }
        try context.save()
        return linked
    }

    /// Überträgt die Felder des Entwurfs. Muskeln werden komplett ersetzt.
    private func apply(_ draft: ExerciseDraft, to exercise: Exercise) {
        exercise.name = draft.trimmedName
        exercise.kind = draft.kind
        exercise.equipment = draft.equipment
        exercise.isUnilateral = draft.isUnilateral
        exercise.defaultRestSeconds = draft.restSeconds

        for target in exercise.muscleTargets ?? [] {
            context.delete(target)
        }
        let primary = draft.primaryMuscles.sorted { $0.rawValue < $1.rawValue }
        let secondary = draft.secondaryMuscles.subtracting(draft.primaryMuscles).sorted { $0.rawValue < $1.rawValue }
        exercise.muscleTargets = primary.map { MuscleTarget(muscle: $0, role: .primary) }
            + secondary.map { MuscleTarget(muscle: $0, role: .secondary) }
    }
}

// MARK: - Varianten und Notizen

extension SwiftDataExerciseRepository {
    @discardableResult
    public func save(_ draft: VariantDraft, to variant: ExerciseVariant?, of exercise: Exercise) throws -> ExerciseVariant {
        guard draft.isValid else { throw ExerciseRepositoryError.invalidVariant }

        let target = variant ?? ExerciseVariant(name: draft.trimmedName)
        if variant == nil {
            context.insert(target)
            target.exercise = exercise
        }
        target.name = draft.trimmedName
        target.equipment = draft.equipment
        target.weightStep = draft.weightStep
        target.barWeight = draft.barWeight
        target.isPlateLoaded = draft.isPlateLoaded
        target.minimumWeight = draft.minimumWeight
        target.maximumWeight = draft.maximumWeight
        target.addOnWeight = draft.addOnWeight
        target.customWeightsRaw = draft.customWeights.isEmpty ? nil : AvailableWeights.storageString(draft.customWeights)
        target.machineSettingsRaw = draft.machineSettings.storageString
        try context.save()
        return target
    }

    public func setArchived(_ isArchived: Bool, for variant: ExerciseVariant) throws {
        variant.isArchived = isArchived
        try context.save()
    }

    @discardableResult
    public func saveNote(_ text: String, to note: ExerciseNote?, of exercise: Exercise, variant: ExerciseVariant?) throws -> ExerciseNote {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ExerciseRepositoryError.emptyNote }

        let target = note ?? ExerciseNote(text: trimmed)
        if note == nil {
            context.insert(target)
            target.exercise = exercise
        }
        target.text = trimmed
        target.variant = variant
        target.updatedAt = .now
        try context.save()
        return target
    }

    public func delete(_ note: ExerciseNote) throws {
        context.delete(note)
        try context.save()
    }
}

// MARK: - Ersatzübungen

extension SwiftDataExerciseRepository {
    public func addAlternative(_ alternative: Exercise, to exercise: Exercise) throws {
        guard alternative.id != exercise.id,
              !(exercise.alternatives ?? []).contains(where: { $0.alternative?.id == alternative.id }) else { return }
        let link = ExerciseAlternative(order: (exercise.alternatives ?? []).map(\.order).max().map { $0 + 1 } ?? 0)
        context.insert(link)
        link.exercise = exercise
        link.alternative = alternative
        try context.save()
    }

    public func removeAlternative(_ alternative: Exercise, from exercise: Exercise) throws {
        for link in exercise.alternatives ?? [] where link.alternative?.id == alternative.id {
            context.delete(link)
        }
        try context.save()
    }
}

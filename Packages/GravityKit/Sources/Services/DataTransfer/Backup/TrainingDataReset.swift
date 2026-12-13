import Domain
import Foundation
import Persistence
import SwiftData

/// Was „Testdaten löschen“ entfernt hat.
public struct TrainingDataResetSummary: Hashable, Sendable {
    public var workoutCount: Int
    public var setCount: Int
    public var measurementCount: Int
    public var painNoteCount: Int

    public init(workoutCount: Int = 0, setCount: Int = 0, measurementCount: Int = 0, painNoteCount: Int = 0) {
        self.workoutCount = workoutCount
        self.setCount = setCount
        self.measurementCount = measurementCount
        self.painNoteCount = painNoteCount
    }
}

/// Löscht alles, was beim Ausprobieren entstanden ist, und behält die Einrichtung.
///
/// Weg: Trainings mit Übungen und Sätzen (auch GtG und Zuhause-Einheiten), Körperwerte, Schmerznotizen
/// und Import-Protokolle. Abzeichen, Serien und Bestleistungen berechnet Gravity aus den Trainings,
/// sie fangen damit ebenfalls bei null an. Ziele bleiben, gelten aber wieder als offen.
///
/// Bleibt: Pläne, Vorlagen, Übungen samt Notizen, Scheiben und Stangen sowie alle Einstellungen.
enum TrainingDataReset {
    @MainActor
    static func run(in context: ModelContext, defaults: UserDefaults) throws -> TrainingDataResetSummary {
        let summary = TrainingDataResetSummary(
            workoutCount: try context.fetchCount(FetchDescriptor<Workout>()),
            setCount: try context.fetchCount(FetchDescriptor<SetEntry>()),
            measurementCount: try context.fetchCount(FetchDescriptor<BodyMeasurement>()),
            painNoteCount: try context.fetchCount(FetchDescriptor<PainNote>())
        )
        do {
            // Einzeln statt per Stapel-Löschung, damit SwiftData die Beziehungen sauber auflöst.
            try deleteEach(Workout.self, in: context)
            try deleteEach(WorkoutExercise.self, in: context)
            try deleteEach(SetEntry.self, in: context)
            try deleteEach(BodyMeasurement.self, in: context)
            try deleteEach(PainNote.self, in: context)
            try deleteEach(ImportRecord.self, in: context)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        reopenGoals(in: defaults)
        return summary
    }

    /// Ein mit Testdaten „erreichtes“ Ziel soll wieder offen sein.
    private static func reopenGoals(in defaults: UserDefaults) {
        guard let raw = defaults.string(forKey: TrainingGoals.storageKey),
              var goals = TrainingGoals(rawValue: raw) else { return }
        for index in goals.items.indices {
            goals.items[index].achievedAt = nil
        }
        defaults.set(goals.rawValue, forKey: TrainingGoals.storageKey)
    }

    @MainActor
    private static func deleteEach<Model: PersistentModel>(_ type: Model.Type, in context: ModelContext) throws {
        for model in try context.fetch(FetchDescriptor<Model>()) {
            context.delete(model)
        }
    }
}

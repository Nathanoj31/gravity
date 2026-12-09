import Foundation
import SwiftData

/// Vorgefertigte Abfragen für Listen, die mit `@Query` live aktualisiert werden
/// (architecture.md, Abschnitt 2.2: Query-Helfer statt eigener SwiftData-Abfragen in Features).
public enum GravityQueries {
    /// Abgeschlossene Trainings, neueste zuerst.
    public static var finishedWorkouts: FetchDescriptor<Workout> {
        FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.endedAt != nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
    }

    /// Alle nicht archivierten Übungen, alphabetisch.
    public static var activeExercises: FetchDescriptor<Exercise> {
        FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { $0.isArchived == false },
            sortBy: [SortDescriptor(\.name)]
        )
    }

    /// Übungen, die zu einer Skill-Stufe gehören (CA-01), für Skill-Auswertungen und Abzeichen.
    public static var skillExercises: FetchDescriptor<Exercise> {
        FetchDescriptor<Exercise>(predicate: #Predicate<Exercise> { $0.skillStageRaw != nil })
    }

    /// Archivierte Übungen, alphabetisch.
    public static var archivedExercises: FetchDescriptor<Exercise> {
        FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { $0.isArchived == true },
            sortBy: [SortDescriptor(\.name)]
        )
    }

    /// Nicht archivierte Pläne, zuletzt angelegte zuerst (Sortierung nach Nutzung macht die Ansicht).
    public static var activePlans: FetchDescriptor<Plan> {
        FetchDescriptor<Plan>(
            predicate: #Predicate<Plan> { $0.isArchived == false },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
    }

    /// Alle Vorlagen (PL-04), zuletzt angelegte zuerst.
    public static var templates: FetchDescriptor<WorkoutTemplate> {
        FetchDescriptor<WorkoutTemplate>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
    }

    /// Aktive Schmerznotizen (BO-06), neueste zuerst.
    public static var activePainNotes: FetchDescriptor<PainNote> {
        FetchDescriptor<PainNote>(
            predicate: #Predicate<PainNote> { $0.isActive == true },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
    }

    /// Abgeschlossene Schmerznotizen, neueste zuerst.
    public static var closedPainNotes: FetchDescriptor<PainNote> {
        FetchDescriptor<PainNote>(
            predicate: #Predicate<PainNote> { $0.isActive == false },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
    }

    /// Alle Körperwerte, älteste zuerst (BO-01, BO-02). Die Ansichten gruppieren nach Art.
    public static var bodyMeasurements: FetchDescriptor<BodyMeasurement> {
        FetchDescriptor<BodyMeasurement>(sortBy: [SortDescriptor(\.date)])
    }

    /// Abgeschlossene Trainings ab einem Zeitpunkt, für Regeneration und Belastung (BO-03, BO-04).
    public static func finishedWorkouts(since start: Date) -> FetchDescriptor<Workout> {
        FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.endedAt != nil && $0.startedAt >= start },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
    }
}

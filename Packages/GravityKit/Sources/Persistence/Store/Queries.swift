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

    /// Archivierte Übungen, alphabetisch.
    public static var archivedExercises: FetchDescriptor<Exercise> {
        FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { $0.isArchived == true },
            sortBy: [SortDescriptor(\.name)]
        )
    }
}

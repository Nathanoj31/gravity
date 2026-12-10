import Domain
import Foundation
import SwiftData

public extension GravityQueries {
    /// GtG-Trainings (Grease the Groove), die zwischen `start` und `end` begonnen haben, älteste zuerst.
    static func gtgWorkouts(from start: Date, to end: Date) -> FetchDescriptor<Workout> {
        let kind: String? = TrainingKind.gtg.rawValue
        return FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.trainingKindRaw == kind && $0.startedAt >= start && $0.startedAt < end },
            sortBy: [SortDescriptor(\.startedAt)]
        )
    }
}

public extension Workout {
    /// Abgehakte Sätze eines GtG-Trainings als Zeitpunkt und Wdh., für `GtGProgress`.
    var gtgSets: [(date: Date, reps: Int)] {
        orderedExercises.flatMap { $0.sets ?? [] }.compactMap { set in
            guard let date = set.completedAt else { return nil }
            return (date: date, reps: set.reps ?? 0)
        }
    }
}

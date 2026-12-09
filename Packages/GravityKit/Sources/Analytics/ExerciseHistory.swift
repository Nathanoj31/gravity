import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine

public extension ExerciseVariant {
    /// Umrechnung auf die Referenz-Variante (EX-06).
    var conversion: VariantConversion {
        VariantConversion(factor: conversionFactor, offset: conversionOffset)
    }
}

public extension WorkoutExercise {
    /// Diese Einheit als Eingabe für die StrengthEngine, Gewichte auf die Referenz-Variante normiert.
    /// `nil` ohne Übung oder Training.
    var exerciseSession: ExerciseSession? {
        guard let workout, exercise != nil else { return nil }
        return ExerciseSession(
            workoutID: workout.id,
            date: workout.startedAt,
            sets: loggedSets,
            conversion: variant?.conversion ?? .identity
        )
    }
}

/// Verlauf einer Übung über alle abgeschlossenen Trainings (EX-09, AN-02, AN-03).
@MainActor
public struct ExerciseHistory {
    /// Einheiten mit gezählten Sätzen, älteste zuerst.
    public let entries: [WorkoutExercise]
    public let sessions: [ExerciseSession]

    public init(exercise: Exercise) {
        let entries = (exercise.workoutExercises ?? [])
            .filter { $0.workout?.endedAt != nil }
            .sorted { ($0.workout?.startedAt ?? .distantPast) < ($1.workout?.startedAt ?? .distantPast) }
        var kept: [WorkoutExercise] = []
        var sessions: [ExerciseSession] = []
        for entry in entries {
            guard let session = entry.exerciseSession, !session.countedSets.isEmpty else { continue }
            kept.append(entry)
            sessions.append(session)
        }
        self.entries = kept
        self.sessions = sessions
    }

    public var records: PersonalRecords {
        PersonalRecordFinder().records(in: sessions)
    }

    /// Bestleistungen je Griff (CA-07), Standardgriff zuerst. Leer, wenn es keine gewerteten Sätze gibt.
    public var recordsByGrip: [(grip: Grip?, records: PersonalRecords)] {
        let byGrip = PersonalRecordFinder().recordsByGrip(in: sessions)
        let order: [Grip?] = [nil] + Grip.allCases.map { $0 }
        return order.compactMap { grip in byGrip[grip].map { (grip: grip, records: $0) } }
    }

    /// Bestes geschätztes 1RM je Einheit (AN-02).
    public var oneRepMaxSeries: [DatedValue] {
        let rule = OneRepMax()
        return sessions.compactMap { session in
            rule.best(in: session).map { DatedValue(date: session.date, value: $0) }
        }
    }

    /// Volumen je Einheit.
    public var volumeSeries: [DatedValue] {
        sessions.map { DatedValue(date: $0.date, value: $0.volume) }
    }

    /// Seitenvergleich der letzten Einheiten einer einseitigen Übung, neueste zuerst (WO-08).
    public func sideDifferences(limit: Int = 6) -> [(date: Date, difference: SideDifference)] {
        sessions.suffix(limit).reversed().compactMap { session in
            SideDifference.session(session.sets).map { (date: session.date, difference: $0) }
        }
    }

    /// Die letzten Einheiten, neueste zuerst.
    public func recentEntries(limit: Int = 5) -> [WorkoutExercise] {
        Array(entries.suffix(limit).reversed())
    }
}

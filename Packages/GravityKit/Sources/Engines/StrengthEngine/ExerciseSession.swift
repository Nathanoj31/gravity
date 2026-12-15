import Domain
import Foundation

/// Alle Sätze einer Übung in einem Training: die gemeinsame Eingabe der Engines.
///
/// Gewichte bleiben gerätespezifisch; `conversion` rechnet sie bei Bedarf auf die
/// Referenz-Variante um (EX-06).
public struct ExerciseSession: Hashable, Sendable {
    public var workoutID: UUID
    public var date: Date
    public var sets: [LoggedSet]
    public var conversion: VariantConversion

    public init(workoutID: UUID = UUID(), date: Date, sets: [LoggedSet], conversion: VariantConversion = .identity) {
        self.workoutID = workoutID
        self.date = date
        self.sets = sets
        self.conversion = conversion
    }

    /// Sätze, die in Jonathans Statistik zählen (ohne Aufwärmsätze und Partner).
    public var countedSets: [LoggedSet] {
        sets.filter(\.countsTowardStatistics)
    }

    /// Sätze, die als Bestleistung zählen: gezählt und sauber ausgeführt (CA-08).
    public var recordSets: [LoggedSet] {
        sets.filter(\.countsForRecords)
    }

    /// Bewegte Last eines Satzes, auf die Referenz-Variante umgerechnet.
    /// Bodyweight-Lasten werden nicht umgerechnet, weil sie kein Gerät haben.
    public func normalizedWeight(of set: LoggedSet) -> Double? {
        guard let weight = SetLoad.effectiveWeight(kind: set.kind, values: set.values, bodyweight: set.bodyweight) else {
            return nil
        }
        return set.kind == .weightReps ? conversion.normalized(weight) : weight
    }

    /// Arbeitsvolumen der Einheit in kg (normiert).
    public var volume: Double {
        countedSets.reduce(0) { total, set in
            guard let weight = normalizedWeight(of: set), let reps = set.values.reps else { return total }
            return total + weight * Double(reps) * SetLoad.volumeFactor(kind: set.kind, values: set.values)
        }
    }
}

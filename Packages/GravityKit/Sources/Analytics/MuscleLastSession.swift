import Domain
import Foundation

/// Letztes Training, das einen Muskel belastet hat: wann, welche Einheit und mit welchen Übungen.
///
/// Zeigt in der Regeneration, wodurch ein Muskel noch ermüdet ist (BO-03).
public struct MuscleLastSession: Hashable, Sendable {
    /// Eine Übung der Einheit, die den Muskel trainiert hat.
    public struct ExerciseEntry: Hashable, Sendable {
        public var name: String
        /// Abgehakte Arbeitssätze; Unilateral-Sätze (links und rechts) zählen einmal.
        public var sets: Int
        public var role: MuscleRole

        public init(name: String, sets: Int, role: MuscleRole) {
            self.name = name
            self.sets = sets
            self.role = role
        }
    }

    public var workoutID: UUID
    public var workoutTitle: String
    /// Zeitpunkt des letzten Satzes für diesen Muskel.
    public var date: Date
    /// In Trainingsreihenfolge.
    public var exercises: [ExerciseEntry]

    public init(workoutID: UUID, workoutTitle: String, date: Date, exercises: [ExerciseEntry]) {
        self.workoutID = workoutID
        self.workoutTitle = workoutTitle
        self.date = date
        self.exercises = exercises
    }

    /// Kurzform für Listen, z. B. „Bankdrücken, Dips“ oder „Bankdrücken +2“.
    public var exerciseSummary: String {
        // Primär trainierende Übungen zuerst, sie erklären die Belastung am besten.
        let names = exercises.sorted { $0.role == .primary && $1.role != .primary }.map(\.name)
        guard let first = names.first else { return workoutTitle }
        switch names.count {
        case 1: return first
        case 2: return "\(first), \(names[1])"
        default: return "\(first) +\(names.count - 1)"
        }
    }

    public var totalSets: Int {
        exercises.reduce(0) { $0 + $1.sets }
    }
}

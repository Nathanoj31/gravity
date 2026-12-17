import ActivityKit
import Foundation

/// Daten der Live Activity während eines Trainings (SY-01, SY-02).
///
/// Liegt im Package, damit App und Widget-Extension denselben Typ verwenden.
public struct WorkoutActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var exerciseName: String
        /// z. B. „Satz 2 von 4“.
        public var setLabel: String
        /// Werte des nächsten Satzes, z. B. „80 kg × 8“.
        public var nextSet: String?
        public var restStartedAt: Date?
        public var restEndsAt: Date?
        /// Erledigte Sätze im ganzen Training.
        public var completedSets: Int
        /// Alle Sätze im ganzen Training (für den Fortschritt).
        public var totalSets: Int
        /// Erledigte und geplante Sätze der aktuellen Übung, für die Segmentanzeige.
        public var exerciseSetsDone: Int
        public var exerciseSetsTotal: Int
        /// Die Übung danach mit ihren ersten Werten, z. B. „Rudern“ und „60 kg × 10“.
        public var nextExerciseName: String?
        public var nextExerciseSet: String?
        /// Letzter frischer Pulswert von der Apple Watch.
        public var heartRate: Int?
        /// Aktive kcal seit Trainingsbeginn, von der Apple Watch (Ideenliste 15.12., 9C).
        public var activeEnergy: Int?
        public var lockerNumber: String?

        public init(
            exerciseName: String,
            setLabel: String,
            nextSet: String? = nil,
            restStartedAt: Date? = nil,
            restEndsAt: Date? = nil,
            completedSets: Int = 0,
            totalSets: Int = 0,
            exerciseSetsDone: Int = 0,
            exerciseSetsTotal: Int = 0,
            nextExerciseName: String? = nil,
            nextExerciseSet: String? = nil,
            heartRate: Int? = nil,
            activeEnergy: Int? = nil,
            lockerNumber: String? = nil
        ) {
            self.exerciseName = exerciseName
            self.setLabel = setLabel
            self.nextSet = nextSet
            self.restStartedAt = restStartedAt
            self.restEndsAt = restEndsAt
            self.completedSets = completedSets
            self.totalSets = totalSets
            self.exerciseSetsDone = exerciseSetsDone
            self.exerciseSetsTotal = exerciseSetsTotal
            self.nextExerciseName = nextExerciseName
            self.nextExerciseSet = nextExerciseSet
            self.heartRate = heartRate
            self.activeEnergy = activeEnergy
            self.lockerNumber = lockerNumber
        }

        /// Anteil erledigter Sätze im ganzen Training, 0 bis 1.
        public var workoutProgress: Double {
            totalSets > 0 ? min(Double(completedSets) / Double(totalSets), 1) : 0
        }

        /// Laufende Pause, falls ihr Ende noch nicht erreicht ist.
        public func restInterval(at date: Date = .now) -> ClosedRange<Date>? {
            guard let restStartedAt, let restEndsAt, restEndsAt > date, restStartedAt <= restEndsAt else { return nil }
            return restStartedAt...restEndsAt
        }
    }

    public var workoutTitle: String
    public var startedAt: Date

    public init(workoutTitle: String, startedAt: Date) {
        self.workoutTitle = workoutTitle
        self.startedAt = startedAt
    }
}

/// Alles, was die Live Activity für einen Stand braucht.
public struct WorkoutActivitySnapshot: Hashable, Sendable {
    public var title: String
    public var startedAt: Date
    public var state: WorkoutActivityAttributes.ContentState

    public init(title: String, startedAt: Date, state: WorkoutActivityAttributes.ContentState) {
        self.title = title
        self.startedAt = startedAt
        self.state = state
    }
}

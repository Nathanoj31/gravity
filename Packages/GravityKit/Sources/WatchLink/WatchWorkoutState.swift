import Domain
import Foundation

/// Was die Apple Watch vom laufenden Training zeigt: aktueller Satz, Werte, Pause (WA-01 bis WA-04).
///
/// Das iPhone ist die Quelle der Wahrheit. Es schickt bei jeder Änderung einen neuen Stand;
/// die Watch zeigt ihn an und schickt nur Befehle zurück (`WatchCommand`).
public struct WatchWorkoutState: Codable, Equatable, Sendable {
    /// Der Satz, der als Nächstes dran ist.
    public struct CurrentSet: Codable, Equatable, Sendable {
        /// ID des ersten Satzes der Gruppe, damit ein verspäteter Haken nie den falschen Satz trifft.
        public var setID: UUID
        public var exerciseName: String
        /// z. B. „Satz 2 von 4“.
        public var label: String
        /// Gewicht in kg (Gewicht, Zusatzgewicht oder Unterstützung); `nil`, wenn die Übung kein Gewicht hat.
        public var load: Double?
        /// „+“ bei Zusatzgewicht, „−“ bei Unterstützung, sonst leer.
        public var loadPrefix: String
        public var reps: Int?
        /// Ob die Übung ein Gewicht hat (sonst nur Wdh.).
        public var hasLoad: Bool
        /// Gewichte des Geräts, damit die Digital Crown nur echte Stufen anfährt.
        public var weights: AvailableWeights

        public init(
            setID: UUID,
            exerciseName: String,
            label: String,
            load: Double?,
            loadPrefix: String = "",
            reps: Int?,
            hasLoad: Bool,
            weights: AvailableWeights
        ) {
            self.setID = setID
            self.exerciseName = exerciseName
            self.label = label
            self.load = load
            self.loadPrefix = loadPrefix
            self.reps = reps
            self.hasLoad = hasLoad
            self.weights = weights
        }
    }

    /// Eine Übung des Trainings für die Übersichtsseite der Watch (Ideenliste 15.12., Punkt 8).
    public struct ExerciseItem: Codable, Equatable, Sendable, Identifiable {
        /// ID des Trainings-Eintrags (`WorkoutExercise.id`).
        public var id: UUID
        public var name: String
        public var doneSets: Int
        public var totalSets: Int

        public init(id: UUID, name: String, doneSets: Int, totalSets: Int) {
            self.id = id
            self.name = name
            self.doneSets = doneSets
            self.totalSets = totalSets
        }

        public var isDone: Bool {
            totalSets > 0 && doneSets >= totalSets
        }
    }

    public var isActive: Bool
    public var title: String
    public var startedAt: Date?
    public var current: CurrentSet?
    public var restStartedAt: Date?
    public var restEndsAt: Date?
    /// Übung danach, z. B. für die Pause.
    public var nextExerciseName: String?
    public var lockerNumber: String?
    /// Einheit für die Anzeige, z. B. „kg“, und Umrechnung aus Kilogramm.
    public var weightUnit: String
    public var weightUnitFactor: Double
    /// Alle Übungen in Trainingsreihenfolge.
    public var exercises: [ExerciseItem]
    /// Übung, deren Satz gerade dran ist.
    public var currentExerciseID: UUID?

    public init(
        isActive: Bool,
        title: String = "",
        startedAt: Date? = nil,
        current: CurrentSet? = nil,
        restStartedAt: Date? = nil,
        restEndsAt: Date? = nil,
        nextExerciseName: String? = nil,
        lockerNumber: String? = nil,
        weightUnit: String = "kg",
        weightUnitFactor: Double = 1,
        exercises: [ExerciseItem] = [],
        currentExerciseID: UUID? = nil
    ) {
        self.isActive = isActive
        self.title = title
        self.startedAt = startedAt
        self.current = current
        self.restStartedAt = restStartedAt
        self.restEndsAt = restEndsAt
        self.nextExerciseName = nextExerciseName
        self.lockerNumber = lockerNumber
        self.weightUnit = weightUnit
        self.weightUnitFactor = weightUnitFactor
        self.exercises = exercises
        self.currentExerciseID = currentExerciseID
    }

    /// Erledigte und alle Sätze des Trainings.
    public var setProgress: (done: Int, total: Int) {
        exercises.reduce((0, 0)) { ($0.0 + $1.doneSets, $0.1 + $1.totalSets) }
    }

    /// Kein Training aktiv.
    public static let inactive = Self(isActive: false)

    /// Laufende Pause, falls ihr Ende noch nicht erreicht ist.
    public func restInterval(at date: Date = .now) -> ClosedRange<Date>? {
        guard let restStartedAt, let restEndsAt, restEndsAt > date, restStartedAt <= restEndsAt else { return nil }
        return restStartedAt...restEndsAt
    }

    /// Ob alle Sätze erledigt sind.
    public var isAllDone: Bool {
        isActive && current == nil
    }
}

/// Befehle von der Watch an das iPhone.
public enum WatchCommand: Codable, Equatable, Sendable {
    /// Satz mit den Werten von der Watch abhaken.
    case completeSet(setID: UUID, load: Double?, reps: Int?)
    case skipRest
    /// Pause um 15 Sekunden verlängern.
    case extendRest
    /// Live-Puls vom Sensor der Watch.
    case heartRate(beatsPerMinute: Int, date: Date)
    /// Die Watch ist gerade gestartet und will den aktuellen Stand.
    case requestState
    /// GtG: ein Satz mit den eingestellten Wdh., zum Zeitpunkt des Tipps (auch wenn er später ankommt).
    case logGtGSet(date: Date)
    /// GtG: letzten Satz des Tages zurücknehmen.
    case undoGtGSet(date: Date)
    /// Training mit diesem Plan-Tag auf dem iPhone starten (Start-Knopf auf der Seite „Heute“).
    case startPlanDay(id: UUID)
    /// Diese Übung als Nächstes machen (Tipp in der Übungsliste der Watch), wie „Jetzt machen“ am iPhone.
    case startExercise(id: UUID)
    /// Bisher verbrannte aktive Energie im laufenden Training, gemessen von der Watch.
    case activeEnergy(kilocalories: Double)
}

/// Verpackung für WatchConnectivity: Nachrichten sind Wörterbücher mit Property-List-Werten.
public enum WatchLinkCoding {
    static let stateKey = "state"
    static let commandKey = "command"

    public static func message(for state: WatchWorkoutState) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(state) else { return [:] }
        return [stateKey: data]
    }

    public static func message(for command: WatchCommand) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(command) else { return [:] }
        return [commandKey: data]
    }

    public static func state(from message: [String: Any]) -> WatchWorkoutState? {
        guard let data = message[stateKey] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchWorkoutState.self, from: data)
    }

    public static func command(from message: [String: Any]) -> WatchCommand? {
        guard let data = message[commandKey] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchCommand.self, from: data)
    }
}

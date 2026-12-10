/// Art einer Trainingseinheit. Bestimmt, in welchen Teil des Wochenziels sie zählt.
///
/// Gespeichert als Rohwert in `Workout.trainingKindRaw` (seit Schema V5). Fehlt der Wert, ist es ein Gym-Training
/// (alle Trainings vor V5).
public enum TrainingKind: String, CaseIterable, Codable, Sendable {
    /// Im Gym, live geloggt, nachgetragen oder aus Health übernommenes Krafttraining.
    case gym
    /// Zuhause- oder Skill-Einheit, z. B. Handstand oder die Samstagseinheit (`HomeRoutine`).
    case home
    /// Grease the Groove: über den Tag verteilte Einzelsätze, ein Training je Tag.
    case gtg

    /// Liest den gespeicherten Rohwert; `nil` oder Unbekanntes gilt als Gym.
    public init(storedValue: String?) {
        self = storedValue.flatMap(TrainingKind.init(rawValue:)) ?? .gym
    }
}

/// Kennung einer Zuhause-Vorlage, gespeichert in `Workout.routineID`.
///
/// Die Kennungen sind stabil (Wochenziel, Erinnerungen und Backups verweisen darauf) und dürfen sich nie ändern.
public struct HomeRoutine: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    /// Kurze Handstand-Einheit mit Halte-Timer.
    public static let handstand = HomeRoutine(id: "handstand", name: String(localized: "Handstand"))
    /// Calisthenics-Einheit am Samstag zuhause.
    public static let saturday = HomeRoutine(id: "samstag", name: String(localized: "Samstagseinheit"))

    /// Fest eingebaute Vorlagen.
    public static let builtIn: [HomeRoutine] = [.handstand, .saturday]
}

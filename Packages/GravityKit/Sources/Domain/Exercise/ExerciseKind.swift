/// Übungstyp; bestimmt, welche Werte ein Satz erfasst (EX-03).
public enum ExerciseKind: String, CaseIterable, Codable, Sendable {
    /// Gewicht × Wiederholungen.
    case weightReps
    /// Reines Körpergewicht.
    case bodyweight
    /// Körpergewicht plus Zusatzgewicht (z. B. Dips mit Gürtel).
    case weightedBodyweight
    /// Körpergewicht mit Unterstützung (z. B. Klimmzugmaschine).
    case assistedBodyweight
    /// Halten auf Zeit (z. B. Plank).
    case duration
    /// Cardio mit Dauer, Distanz, Steigung, Watt, Stufe.
    case cardio

    public var displayName: String {
        switch self {
        case .weightReps: "Gewicht × Wdh."
        case .bodyweight: "Körpergewicht"
        case .weightedBodyweight: "Körpergewicht + Zusatz"
        case .assistedBodyweight: "Körpergewicht mit Unterstützung"
        case .duration: "Zeit"
        case .cardio: "Cardio"
        }
    }

    /// Ob das gespeicherte Körpergewicht in Volumen und 1RM einfließt (WO-09, Abschnitt 4.8).
    public var usesBodyweight: Bool {
        switch self {
        case .bodyweight, .weightedBodyweight, .assistedBodyweight: true
        case .weightReps, .duration, .cardio: false
        }
    }
}

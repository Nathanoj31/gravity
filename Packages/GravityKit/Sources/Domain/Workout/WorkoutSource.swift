/// Herkunft eines Trainings.
public enum WorkoutSource: String, CaseIterable, Codable, Sendable {
    /// Live im Gym geloggt.
    case live
    /// Nachträglich erfasst (WO-21).
    case manual
    /// Importiert, z. B. aus Apple Health (DA-06).
    case imported
}

/// Satztyp (WO-07). Supersätze werden über die Gruppierung der Übungen abgebildet,
/// nicht über einen eigenen Satztyp (`supersetGroup` am Workout- bzw. Plan-Eintrag).
public enum SetType: String, CaseIterable, Codable, Sendable {
    case working
    case warmup
    case drop
    case failure

    public var displayName: String {
        switch self {
        case .working: "Arbeitssatz"
        case .warmup: "Aufwärmsatz"
        case .drop: "Dropset"
        case .failure: "Bis Versagen"
        }
    }

    /// Aufwärmsätze zählen nicht ins Arbeitsvolumen (WO-07).
    public var countsTowardWorkingVolume: Bool {
        self != .warmup
    }
}

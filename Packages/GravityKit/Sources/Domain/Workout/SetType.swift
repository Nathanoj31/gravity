/// Satztyp (WO-07). Supersätze werden über die Gruppierung der Übungen abgebildet,
/// nicht über einen eigenen Satztyp (`supersetGroup` am Workout- bzw. Plan-Eintrag).
public enum SetType: String, CaseIterable, Codable, Sendable {
    case working
    case warmup
    case drop
    case failure
    /// Max-Test: so viele Wdh. bzw. so lange halten wie möglich (CA-09). Zählt wie ein Arbeitssatz.
    case maxTest

    public var displayName: String {
        switch self {
        case .working: "Arbeitssatz"
        case .warmup: "Aufwärmsatz"
        case .drop: "Dropset"
        case .failure: "Bis Versagen"
        case .maxTest: "Max-Test"
        }
    }

    /// Aufwärmsätze zählen nicht ins Arbeitsvolumen (WO-07).
    public var countsTowardWorkingVolume: Bool {
        self != .warmup
    }
}

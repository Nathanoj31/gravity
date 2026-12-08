/// Ausführung der Wiederholungen eines Satzes (CA-08).
///
/// Unsaubere Sätze (mit Schwung oder Kipping) zählen ins Volumen, aber nie als Bestleistung
/// und nie für eine Skill-Stufe.
public enum RepQuality: String, CaseIterable, Codable, Sendable {
    case clean
    case kipping

    public var displayName: String {
        switch self {
        case .clean: "Sauber"
        case .kipping: "Mit Schwung/Kipping"
        }
    }

    /// Kurzform für Kapseln und Listen.
    public var shortName: String {
        switch self {
        case .clean: "Sauber"
        case .kipping: "Kipping"
        }
    }

    public var countsForRecords: Bool {
        self == .clean
    }
}

/// Seite eines Satzes für Unilateral-Tracking (WO-08).
public enum SetSide: String, CaseIterable, Codable, Sendable {
    case both
    case left
    case right

    public var displayName: String {
        switch self {
        case .both: "Beide"
        case .left: "Links"
        case .right: "Rechts"
        }
    }
}

/// Wem ein Satz gehört: Jonathan (`user`) oder Trainingspartner (WO-17). Partnerwerte fließen nicht in Jonathans Statistik.
public enum SetParticipant: String, CaseIterable, Codable, Sendable {
    case user
    case partner

    public var countsTowardStatistics: Bool {
        self == .user
    }
}

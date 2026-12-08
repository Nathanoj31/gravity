/// Zusatzlast, die man einmal anlegt und die dann für alle folgenden Sätze gilt (CA-06).
public enum WornLoadKind: String, CaseIterable, Codable, Sendable {
    /// Gewichtsweste: feste Last.
    case vest
    /// Dip-Gürtel: Scheiben oder Kettlebell, Last je Satz änderbar.
    case belt

    public var displayName: String {
        switch self {
        case .vest: "Weste"
        case .belt: "Gürtel"
        }
    }
}

/// Angelegte Zusatzlast eines Trainings, z. B. „Weste 10 kg“.
///
/// Wird als kurzer Text gespeichert (`vest:10`), damit das Datenmodell nur ein optionales Feld braucht.
public struct WornLoad: Hashable, Codable, Sendable {
    public var kind: WornLoadKind
    /// Last in kg.
    public var kilograms: Double

    public init(kind: WornLoadKind, kilograms: Double) {
        self.kind = kind
        self.kilograms = kilograms
    }

    public init?(rawValue: String?) {
        guard let rawValue else { return nil }
        let parts = rawValue.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let kind = WornLoadKind(rawValue: parts[0]),
              let kilograms = Double(parts[1]), kilograms > 0 else { return nil }
        self.init(kind: kind, kilograms: kilograms)
    }

    public var rawValue: String {
        "\(kind.rawValue):\(kilograms)"
    }
}

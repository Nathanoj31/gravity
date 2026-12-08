/// Wie ein Satz ausgeführt wurde: Griff, Sauberkeit, Band und angelegte Zusatzlast (CA-04, CA-06 bis CA-08).
///
/// Ergänzt die Messwerte (`SetValues`): Die kg von Band und Weste stehen dort als Unterstützung bzw.
/// Zusatzgewicht, hier steht nur, woher sie kommen.
public struct SetTechnique: Hashable, Codable, Sendable {
    /// `nil` = Standardgriff der Übung.
    public var grip: Grip?
    public var quality: RepQuality
    public var band: ResistanceBand?
    public var wornLoad: WornLoadKind?

    public init(grip: Grip? = nil, quality: RepQuality = .clean, band: ResistanceBand? = nil, wornLoad: WornLoadKind? = nil) {
        self.grip = grip
        self.quality = quality
        self.band = band
        self.wornLoad = wornLoad
    }

    public static let standard = Self()
}

public extension ExerciseKind {
    /// Körpergewichtsübungen, bei denen Griff, Band, Weste und Kipping eine Rolle spielen.
    var isCalisthenics: Bool {
        usesBodyweight
    }

    /// Ob ein Band als Hilfe passt: bei reinem Körpergewicht und Übungen mit Unterstützung.
    var supportsBand: Bool {
        self == .bodyweight || self == .assistedBodyweight
    }

    /// Ob eine angelegte Weste oder ein Gürtel ins Zusatzgewicht geht.
    var supportsWornLoad: Bool {
        self == .bodyweight || self == .weightedBodyweight
    }
}

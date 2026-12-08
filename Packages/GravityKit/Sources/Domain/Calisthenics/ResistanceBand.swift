/// Widerstandsband als Hilfe bei Klimmzügen, Dips oder Muscle-ups (CA-04).
///
/// Die Hilfe in kg ist ein Richtwert gängiger Loop-Bänder (Mitte des Herstellerbereichs). Sie wird beim
/// Satz als Unterstützung gespeichert, damit Volumen und Fortschritt bis zur freien Ausführung sichtbar werden.
public enum ResistanceBand: String, CaseIterable, Codable, Sendable {
    case yellow
    case red
    case black
    case purple
    case green
    case blue

    public var displayName: String {
        switch self {
        case .yellow: "Gelb"
        case .red: "Rot"
        case .black: "Schwarz"
        case .purple: "Lila"
        case .green: "Grün"
        case .blue: "Blau"
        }
    }

    /// Ungefähre Hilfe in kg im unteren Umkehrpunkt.
    public var assistKilograms: Double {
        switch self {
        case .yellow: 7
        case .red: 15
        case .black: 25
        case .purple: 35
        case .green: 45
        case .blue: 55
        }
    }

    /// Farbe des Bands als RGB-Hexwert; das DesignSystem macht daraus eine Farbe.
    public var colorHex: UInt32 {
        switch self {
        case .yellow: 0xFFD60A
        case .red: 0xFF453A
        case .black: 0x8E8E93
        case .purple: 0xBF5AF2
        case .green: 0x30D158
        case .blue: 0x0A84FF
        }
    }
}

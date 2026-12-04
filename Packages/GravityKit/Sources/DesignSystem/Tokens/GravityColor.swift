import SwiftUI

/// Farbpalette von Gravity. Nur Dark Mode (RA-06): dunkelgrauer Hintergrund,
/// Kacheln eine Stufe heller, Akzente nach Bedeutung (design.md, Abschnitt 4).
///
/// Die Primärfarbe kommt über `.tint` aus der Umgebung, damit sie in den
/// Einstellungen änderbar bleibt (SE-02). Standard ist `accentDefault`.
public enum GravityColor {
    // MARK: Primärfarbe

    /// Standard-Akzent Rot `#FF3030`.
    public static var accentDefault: Color { Color(hex: 0xFF3030) }

    /// Gewählte Akzentfarbe aus den Einstellungen (SE-02), sonst Rot.
    public static var accent: Color { AccentChoice.current.color }

    // MARK: Flächen

    /// Seitenhintergrund: kühles Graphit statt reinem Schwarz.
    public static var background: Color { Color(hex: 0x15161B) }
    /// Panels und Karten, eine Stufe heller als der Hintergrund.
    public static var surface: Color { Color(hex: 0x212329) }
    /// Elemente auf Panels, z. B. Eingabefelder, Icon-Hintergründe oder die aktive Pille im Umschalter.
    public static var surfaceElevated: Color { Color(hex: 0x2E3038) }
    /// Oberer Bereich einer Detailansicht (Kopf, Diagramm, Zeitraum). Geht nahtlos in `background` über.
    public static var hero: Color { Color(hex: 0x262931) }
    /// Feine Trennlinien innerhalb eines Panels statt einzelner Boxen.
    public static var hairline: Color { .white.opacity(0.07) }
    /// Feiner Rand um Panels, damit sie sich vom Hintergrund abheben.
    public static var panelBorder: Color { .white.opacity(0.06) }

    // MARK: Text

    public static var textPrimary: Color { .white }
    public static var textSecondary: Color { .white.opacity(0.62) }
    public static var textTertiary: Color { .white.opacity(0.38) }

    // MARK: Semantische Akzente

    public static var strength: Color { Color(hex: 0xFF9F0A) }
    public static var cardio: Color { Color(hex: 0x40C8E0) }
    public static var body: Color { Color(hex: 0x0A84FF) }
    public static var recovery: Color { Color(hex: 0x30D158) }
    public static var warning: Color { Color(hex: 0xFFD60A) }
    /// Gym-Auslastung: eigenes Violett, damit sie sich von Cardio und der Akzentfarbe abhebt.
    public static var occupancy: Color { Color(hex: 0x9F8CFF) }
    /// Persönliche Bestleistungen und Highlights.
    public static var highlight: Color { Color(hex: 0xFFB340) }

    // MARK: Veränderungen

    /// Verbesserung gegenüber dem Vergleichszeitraum.
    public static var positive: Color { Color(hex: 0x32D74B) }
    /// Verschlechterung gegenüber dem Vergleichszeitraum.
    public static var negative: Color { Color(hex: 0xFF6B4A) }
    /// Vergleichslinien und inaktive Segmente in Charts.
    public static var muted: Color { .white.opacity(0.22) }

    /// Farbe für einen Erholungsgrad 0–100 %: Rot (frisch belastet) über Gelb bis Grün (BO-03).
    public static func recovery(percent: Double) -> Color {
        switch RecoveryLevel(percent: percent) {
        case .strained: Color(hex: 0xFF453A)
        case .recovering: warning
        case .recovered: recovery
        }
    }
}

/// Stufe eines Erholungsgrads für die Farbgebung.
public enum RecoveryLevel: Equatable, Sendable {
    case strained
    case recovering
    case recovered

    public init(percent: Double) {
        switch percent {
        case ..<40: self = .strained
        case ..<80: self = .recovering
        default: self = .recovered
        }
    }
}

public extension Color {
    /// Farbe aus einem RGB-Hexwert, z. B. `Color(hex: 0xFF3030)`.
    init(hex: UInt32, opacity: Double = 1) {
        let components = RGBComponents(hex: hex)
        self.init(.sRGB, red: components.red, green: components.green, blue: components.blue, opacity: opacity)
    }
}

/// Zerlegt einen RGB-Hexwert in Anteile von 0 bis 1.
public struct RGBComponents: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }
}

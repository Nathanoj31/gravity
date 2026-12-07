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

    // MARK: Farbsemantik
    //
    // Jede Farbe hat genau eine Aufgabe (docs/design-system.md, Abschnitt „Farben“):
    // - `Action`: was man antippen kann. Die Akzentfarbe gibt es nur hier.
    // - `Status`: Bewertung eines Zustands (gut / Achtung / schlecht).
    // - `Data`: Kategorie eines Messwerts (Kraft, Cardio, Körper …), nie eine Bewertung.
    // Eine Farbe aus einer Gruppe nie für die Aufgabe einer anderen Gruppe nehmen.

    /// Interaktive Elemente.
    public enum Action {
        /// Die eine Hauptaktion eines Screens (z. B. „Training starten“), Auswahl-Zustände und „Jetzt“-Markierungen.
        /// Nicht für Textlinks, „+“-Knöpfe, Datenreihen oder Status.
        public static var primary: Color { GravityColor.accent }
        /// Alle anderen Aktionen: Textlinks wie „Bearbeiten“, runde Symbol-Knöpfe, Chips.
        public static var secondary: Color { GravityColor.textSecondary }
        /// Löschen und andere Aktionen, die etwas zerstören.
        public static var destructive: Color { Color(hex: 0xFF453A) }
    }

    /// Bewertung eines Zustands. Nur dort, wo etwas wirklich gut, kritisch oder schlecht ist.
    public enum Status {
        /// Ziel erreicht, voll erholt, Verbesserung.
        public static var success: Color { Color(hex: 0x32D74B) }
        /// Achtung, Zwischenzustand: erholt sich, Aufwärmsatz, offene Schmerznotiz. Gedämpftes Amber statt Neon-Gelb.
        public static var warning: Color { Color(hex: 0xF2B84B) }
        /// Kritisch oder schlechter: frisch belastet, Verschlechterung, Fehler.
        public static var alert: Color { Color(hex: 0xFF6B4A) }
        /// Kein Befund, Ausgangszustand (z. B. „Keine Schmerznotizen“). Bewusst ohne Farbe.
        public static var neutral: Color { GravityColor.textSecondary }
    }

    /// Kategorien von Messwerten: Titel von Kacheln, Linien und Balken in Diagrammen, Symbole.
    public enum Data {
        /// Krafttraining: Volumen, Gewichte, Sätze, Session-Score, Trainingstage im Kalender.
        public static var strength: Color { Color(hex: 0xFF9F0A) }
        /// Cardio und Puls.
        public static var cardio: Color { Color(hex: 0x40C8E0) }
        /// Körperwerte: Gewicht, Körperfett, Maße.
        public static var body: Color { Color(hex: 0x0A84FF) }
        /// Gym-Auslastung.
        public static var occupancy: Color { Color(hex: 0x9F8CFF) }
        /// Bestleistungen und Rekorde.
        public static var records: Color { Color(hex: 0xFF7AB6) }
        /// Vergleichslinien und inaktive Segmente in Diagrammen.
        public static var comparison: Color { .white.opacity(0.22) }
    }

    // MARK: Ältere Namen
    //
    // Bleiben, damit laufende Arbeit weiter baut. Neuer Code nimmt die Gruppen oben.

    /// Entspricht `Data.strength`.
    public static var strength: Color { Data.strength }
    /// Entspricht `Data.cardio`.
    public static var cardio: Color { Data.cardio }
    /// Entspricht `Data.body`.
    public static var body: Color { Data.body }
    /// Entspricht `Data.occupancy`.
    public static var occupancy: Color { Data.occupancy }
    /// Entspricht `Data.records`.
    public static var highlight: Color { Data.records }
    /// Entspricht `Status.success`.
    public static var recovery: Color { Status.success }
    /// Entspricht `Status.warning`.
    public static var warning: Color { Status.warning }
    /// Entspricht `Status.success`: Verbesserung gegenüber dem Vergleichszeitraum.
    public static var positive: Color { Status.success }
    /// Entspricht `Status.alert`: Verschlechterung gegenüber dem Vergleichszeitraum.
    public static var negative: Color { Status.alert }
    /// Entspricht `Data.comparison`.
    public static var muted: Color { Data.comparison }

    /// Statusfarbe für einen Erholungsgrad 0–100 % (BO-03): belastet, erholt sich, erholt.
    public static func recovery(percent: Double) -> Color {
        switch RecoveryLevel(percent: percent) {
        case .strained: Status.alert
        case .recovering: Status.warning
        case .recovered: Status.success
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

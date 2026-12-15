import SwiftUI

/// Farbpalette von Gravity. Nur Dark Mode (RA-06): echtes Schwarz (OLED, Wahl 1B vom 13.12.2026)
/// mit Sternenhimmel, Akzente nach Bedeutung (docs/design-system.md, Abschnitt 1).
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

    /// Seitenhintergrund: echtes Schwarz (OLED).
    public static var background: Color { .black }
    /// Kacheln, Panels und Karten: klar heller als der Hintergrund, damit jede Kachel für sich steht.
    public static var surface: Color { Color(hex: 0x1C1C1F) }
    /// Füllung von Panels, Kacheln und Karten: `surface`, ganz leicht durchscheinend, damit der
    /// Sternenhimmel zart durchschimmert (genau wie die Karten im Skill-Baum). `.panelSurface()` nutzt sie
    /// automatisch, solange die Einstellung „Sternenhimmel“ an ist, sonst deckend `surface`.
    public static var panelFill: Color { surface.opacity(0.92) }

    /// Panel-Fläche passend zur Einstellung „Sternenhimmel“.
    public static func panelFill(showsStarField: Bool) -> Color {
        showsStarField ? panelFill : surface
    }
    /// Elemente auf Kacheln, z. B. Eingabefelder, Icon-Hintergründe, Balken-Spuren oder die aktive Pille.
    public static var surfaceElevated: Color { Color(hex: 0x2A2A2F) }
    /// Oberer Bereich einer Detailansicht (Kopf, Diagramm, Zeitraum). Geht nahtlos in `background` über.
    public static var hero: Color { Color(hex: 0x0E0E10) }
    /// Feine Trennlinien innerhalb eines Panels.
    public static var hairline: Color { .white.opacity(0.07) }
    /// Sehr feiner heller Rand um Kacheln; die Helligkeit der Fläche trägt die Kante, der Rand glättet sie nur.
    public static var panelBorder: Color { .white.opacity(0.035) }
    /// Kontur von Zweitknöpfen, runden Symbol-Knöpfen und Chips (Variante 3C).
    public static var outline: Color { .white.opacity(0.3) }
    /// Eckmarken jeder Fläche (`panelSurface()`). Seit dem Design-Review 15.12.2026 (6B) 45 % statt 22 %, damit man auf
    /// Schwarz und Sternen sieht, wo eine Kachel anfängt.
    public static var cornerMark: Color { .white.opacity(0.45) }
    /// Linien und Eckmarken des Rasters, wenn Kacheln keine eigene Fläche haben (`panelSurface()`).
    public static var gridLine: Color { .white.opacity(0.13) }

    // MARK: Text

    public static var textPrimary: Color { .white }
    public static var textSecondary: Color { .white.opacity(0.62) }
    /// Pfeile in Kacheln, Hinweise, Platzhalter.
    public static var textTertiary: Color { .white.opacity(0.45) }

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
        public static var destructive: Color { Color(hex: 0xEA4B46) }
    }

    /// Bewertung eines Zustands. Nur dort, wo etwas wirklich gut, kritisch oder schlecht ist.
    public enum Status {
        /// Ziel erreicht, voll erholt, Verbesserung.
        public static var success: Color { Color(hex: 0x00E08A) }
        /// Achtung, Zwischenzustand: erholt sich, Aufwärmsatz, offene Schmerznotiz. Leuchtendes Amber (Neon-Palette, Wahl 3B vom 13.12.2026).
        public static var warning: Color { Color(hex: 0xFFB800) }
        /// Kritisch oder schlechter: frisch belastet, Verschlechterung, Fehler.
        public static var alert: Color { Color(hex: 0xEA4B46) }
        /// Kein Befund, Ausgangszustand (z. B. „Keine Schmerznotizen“). Bewusst ohne Farbe.
        public static var neutral: Color { GravityColor.textSecondary }
    }

    /// Kategorien von Messwerten (Neon auf Schwarz, Wahl 3B vom 13.12.2026): Titel von Kacheln, Linien und Balken in Diagrammen, Symbole.
    public enum Data {
        /// Krafttraining: Volumen, Gewichte, Sätze, Session-Score, Trainingstage im Kalender.
        public static var strength: Color { Color(hex: 0xFF6A2B) }
        /// Cardio und Puls.
        public static var cardio: Color { Color(hex: 0x00D1FF) }
        /// Körperwerte: Gewicht, Körperfett, Maße.
        public static var body: Color { Color(hex: 0x5E6BFF) }
        /// Gym-Auslastung.
        public static var occupancy: Color { Color(hex: 0xB15CFF) }
        /// Bestleistungen und Rekorde.
        public static var records: Color { Color(hex: 0xFF4FA3) }
        /// Zuhause- und Skill-Einheiten (Handstand, Samstagseinheit, GtG) im Wochenziel und Kalender.
        public static var home: Color { Color(hex: 0xC77DFF) }
        /// Vergleichslinien und inaktive Segmente in Diagrammen.
        public static var comparison: Color { .white.opacity(0.18) }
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

    /// Muskelfarbe am 3D-Körper nach Erholungsgrad. Bleibt bei den ruhigeren Tönen von vor der Neon-Palette
    /// (Wahl 12A vom 13.12.2026), weil sie auf dem beleuchteten Modell besser wirken; Legende nutzt sie mit.
    public static func bodyModelRecovery(percent: Double) -> Color {
        switch RecoveryLevel(percent: percent) {
        case .strained: Color(hex: 0xEA4B46)
        case .recovering: Color(hex: 0xF2A842)
        case .recovered: Color(hex: 0x7BC290)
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

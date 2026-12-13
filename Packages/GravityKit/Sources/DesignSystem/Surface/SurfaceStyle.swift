import SwiftUI

/// Wie Panels, Karten und Kacheln vom Hintergrund abgesetzt werden (Einstellungen › Darstellung › Flächen).
///
/// Testphase vom 12.12.2026: Jonathan probiert drei Raster ohne sichtbare Boxen aus und entscheidet
/// danach. `boxes` ist der bisherige Look mit Flächen. Gelesen wird der Wert über `\.surfaceStyle`,
/// gesetzt einmal oben in der App aus `SurfaceStyle.storageKey`.
public enum SurfaceStyle: String, CaseIterable, Identifiable, Sendable {
    /// Bisher: eigene, hellere Fläche mit feinem Rand.
    case boxes
    /// A: keine Fläche, Kacheln nur durch feine Linien zwischen ihnen getrennt.
    case hairline
    /// B: keine Fläche, keine Linien, nur Abstand (der Farbstrich über jeder Kachel ist seit 12.12. raus).
    case accentStroke
    /// C: keine Fläche, nur zwei Eckmarken (oben links, unten rechts) wie bei einem Sucher.
    case cornerMarks

    /// UserDefaults-Schlüssel der Einstellung (Standard seit Runde 4: `cornerMarks`).
    public static let storageKey = "settings.surfaceStyle"

    public var id: String { rawValue }

    /// Name in den Einstellungen.
    public var title: String {
        switch self {
        case .boxes: String(localized: "Boxen (bisher)")
        case .hairline: String(localized: "A · Linien")
        case .accentStroke: String(localized: "B · Nur Abstand")
        case .cornerMarks: String(localized: "C · Eckmarken")
        }
    }

    /// Ob Panels und Kacheln eine eigene Fläche bekommen.
    public var showsFill: Bool { self == .boxes }
}

public extension EnvironmentValues {
    /// Gewählter Flächen-Stil, siehe `SurfaceStyle`.
    @Entry var surfaceStyle: SurfaceStyle = .cornerMarks
    /// Spalte einer Kachel im `TileGrid`, damit Kacheln ohne Fläche bündig mit den Abschnittstiteln laufen.
    @Entry var tileGridColumn: TileGridColumn = .standalone
}

/// Lage einer Kachel im 2-spaltigen `TileGrid`.
public enum TileGridColumn: Sendable {
    /// Nicht in einem Raster.
    case standalone
    case leading
    case trailing
}

/// Zwei Eckmarken (oben links, unten rechts) als Rahmen-Ersatz für `SurfaceStyle.cornerMarks`.
struct CornerMarks: Shape {
    var length: CGFloat = 14
    var radius: CGFloat = 6

    /// Strichstärke; die Marken liegen ganz innerhalb der Fläche, damit ein `clipShape` sie nicht anschneidet.
    var lineWidth: CGFloat = 1.5

    func path(in fullRect: CGRect) -> Path {
        let rect = fullRect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        var path = Path()
        // Oben links
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        // Unten rechts
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        return path
    }
}

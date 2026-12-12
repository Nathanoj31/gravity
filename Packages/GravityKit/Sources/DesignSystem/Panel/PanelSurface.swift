import SwiftUI

/// Fläche eines Panels, einer Karte oder Kachel. Wie sie aussieht, entscheidet `\.surfaceStyle`:
/// - `boxes`: eine Stufe heller als der Hintergrund, große Ecken, feiner heller Rand.
/// - `hairline`, `accentStroke`: keine Fläche und kein Rand; das Raster trennt die Inhalte.
/// - `cornerMarks`: keine Fläche, nur zwei Eckmarken.
///
/// Eine ausdrücklich übergebene Hervorhebungsfarbe (z. B. die aktuelle Übung im Training) bleibt in
/// allen Stilen sichtbar, damit der Zustand nicht verloren geht.
struct PanelSurface: ViewModifier {
    let cornerRadius: CGFloat
    let fill: Color?
    @Environment(\.showsStarField) private var showsStarField
    @Environment(\.surfaceStyle) private var surfaceStyle

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        switch surfaceStyle {
        case .boxes:
            content
                .background(fill ?? GravityColor.panelFill(showsStarField: showsStarField), in: shape)
                .overlay { shape.strokeBorder(GravityColor.panelBorder, lineWidth: 1) }
        case .hairline, .accentStroke:
            content
                .background(highlight ?? .clear, in: shape)
        case .cornerMarks:
            content
                .background(highlight ?? .clear, in: shape)
                .overlay {
                    CornerMarks(lineWidth: 1.5)
                        .stroke(GravityColor.gridLine, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .allowsHitTesting(false)
                }
        }
    }

    /// Nur eine echte Hervorhebung, nicht die normale Panel-Fläche.
    private var highlight: Color? {
        guard let fill, fill != GravityColor.surface else { return nil }
        return fill
    }
}

public extension View {
    /// Legt die einheitliche Panel-Fläche hinter den Inhalt (Panels, Kachel-Raster, Karten).
    /// Ohne `fill` passend zur Einstellung „Sternenhimmel“ (`GravityColor.panelFill(showsStarField:)`).
    func panelSurface(cornerRadius: CGFloat = GravityRadius.tile, fill: Color? = nil) -> some View {
        modifier(PanelSurface(cornerRadius: cornerRadius, fill: fill))
    }
}

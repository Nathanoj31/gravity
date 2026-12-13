import SwiftUI

/// Fläche eines Panels, einer Karte oder Kachel: keine Fläche, nur zwei Eckmarken (oben links, unten rechts).
/// Nicht mit `clipShape` in Kachel-Rundung beschneiden, sonst verschwinden die Marken in den Ecken.
///
/// Eine ausdrücklich übergebene Hervorhebungsfarbe (z. B. die aktuelle Übung im Training) bleibt sichtbar,
/// damit der Zustand nicht verloren geht.
struct PanelSurface: ViewModifier {
    let cornerRadius: CGFloat
    let fill: Color?
    func body(content: Content) -> some View {
        content
            .background(highlight ?? .clear, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                CornerMarks(lineWidth: 1.5)
                    .stroke(GravityColor.cornerMark, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .allowsHitTesting(false)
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
    func panelSurface(cornerRadius: CGFloat = GravityRadius.tile, fill: Color? = nil) -> some View {
        modifier(PanelSurface(cornerRadius: cornerRadius, fill: fill))
    }
}

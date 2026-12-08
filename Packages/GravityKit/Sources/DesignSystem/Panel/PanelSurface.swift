import SwiftUI

/// Fläche eines Panels wie bei Bevel: eine Stufe heller als der Hintergrund, große Ecken
/// und ein feiner heller Rand, der die Kante auf dem dunklen Grund sichtbar macht.
struct PanelSurface: ViewModifier {
    let cornerRadius: CGFloat
    let fill: Color

    func body(content: Content) -> some View {
        content
            .background(fill, in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(GravityColor.panelBorder, lineWidth: 1)
            }
    }
}

public extension View {
    /// Legt die einheitliche Panel-Fläche hinter den Inhalt (Panels, Kachel-Raster, Karten).
    func panelSurface(cornerRadius: CGFloat = GravityRadius.tile, fill: Color = GravityColor.panelFill) -> some View {
        modifier(PanelSurface(cornerRadius: cornerRadius, fill: fill))
    }
}

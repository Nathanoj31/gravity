import SwiftUI

/// Kontur statt grauer Fläche für Chips, Pillen, Eingabefelder und Tasten (Runde 5, Wahl 1B und 2B vom 13.12.2026).
public extension View {
    /// Zeichnet nur einen feinen Rand in der Form, ohne Füllung. Die ganze Form bleibt antippbar.
    func outlineBackground<S: InsettableShape>(
        _ shape: S,
        color: Color = GravityColor.outline,
        lineWidth: CGFloat = 1.5
    ) -> some View {
        background { shape.strokeBorder(color, lineWidth: lineWidth) }
            .contentShape(shape)
    }

    /// Wie `outlineBackground`, aber ausgewählt weiß gefüllt (Text darauf schwarz setzen).
    func selectableOutlineBackground<S: InsettableShape>(_ isSelected: Bool, in shape: S) -> some View {
        background {
            if isSelected {
                shape.fill(GravityColor.textPrimary)
            } else {
                shape.strokeBorder(GravityColor.outline, lineWidth: 1.5)
            }
        }
        .contentShape(shape)
    }
}

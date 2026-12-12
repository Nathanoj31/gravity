import DesignSystem
import SwiftUI

/// Platzhalter im Chart-Bereich einer Kachel, solange es für einen Verlauf zu wenige Werte gibt.
/// Ersetzt einen einzelnen, unerklärten Punkt durch einen kurzen Hinweis.
struct TileChartHint: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.gravity(.caption))
            .foregroundStyle(GravityColor.textTertiary)
            .lineLimit(2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }
}

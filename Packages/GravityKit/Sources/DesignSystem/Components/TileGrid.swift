import SwiftUI

/// 2-spaltiges Kachel-Raster wie bei Bevel (docs/design-system.md, Abschnitt 4):
/// jede Kachel steht einzeln mit eigener Fläche, `GravitySpacing.tileGap` Abstand in beide Richtungen.
/// Kacheln einer Zeile sind gleich hoch; eine einzelne letzte Kachel nimmt eine halbe Breite ein.
public struct TileGrid<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Group(subviews: content) { subviews in
            let rows = stride(from: 0, to: subviews.count, by: 2).map { start in
                Array(subviews[start..<min(start + 2, subviews.count)])
            }
            VStack(spacing: GravitySpacing.tileGap) {
                ForEach(rows.indices, id: \.self) { index in
                    HStack(spacing: GravitySpacing.tileGap) {
                        rows[index][0]
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        if rows[index].count > 1 {
                            rows[index][1]
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

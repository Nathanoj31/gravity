import SwiftUI

/// 2-spaltiges Kachel-Raster (design.md, Abschnitt 4). Breite Kacheln können
/// außerhalb des Rasters über die volle Breite gesetzt werden.
public struct TileGrid<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: GravitySpacing.tileGap),
                GridItem(.flexible(), spacing: GravitySpacing.tileGap),
            ],
            spacing: GravitySpacing.tileGap
        ) {
            content
        }
    }
}

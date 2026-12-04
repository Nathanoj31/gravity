import SwiftUI

/// 2-spaltiges Kachel-Raster (design.md, Abschnitt 4).
///
/// Die Kacheln bilden ein zusammenhängendes Panel: ein gemeinsamer Hintergrund, getrennt nur durch
/// feine Linien statt einzelner Boxen. Kacheln im Raster lassen deshalb ihren eigenen Hintergrund weg.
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
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { index in
                    if index > 0 {
                        Rectangle().fill(GravityColor.hairline).frame(height: 1)
                    }
                    HStack(spacing: 0) {
                        rows[index][0]
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        Rectangle().fill(GravityColor.hairline).frame(width: 1)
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
        .environment(\.isInTileGrid, true)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .clipShape(.rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }
}

public extension EnvironmentValues {
    /// `true` innerhalb eines `TileGrid`: Kacheln zeichnen dann keinen eigenen Hintergrund.
    @Entry var isInTileGrid = false
}

import SwiftUI

/// 2-spaltiges Kachel-Raster (docs/design-system.md, Abschnitt 4).
/// Kacheln einer Zeile sind gleich hoch; eine einzelne letzte Kachel nimmt eine halbe Breite ein.
///
/// Je nach `\.surfaceStyle`:
/// - `boxes`: jede Kachel mit eigener Fläche, `GravitySpacing.tileGap` Abstand.
/// - `hairline`: kein Abstand, feine Linien nur zwischen den Kacheln (wie ein Kreuz, ohne Außenrand).
/// - `accentStroke`: kein Rahmen, etwas mehr Abstand; jede Kachel trägt oben einen Farbstrich.
/// - `cornerMarks`: wie `boxes`, aber die Kacheln zeigen nur Eckmarken.
public struct TileGrid<Content: View>: View {
    private let content: Content
    @Environment(\.surfaceStyle) private var surfaceStyle

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Group(subviews: content) { subviews in
            let rows = stride(from: 0, to: subviews.count, by: 2).map { start in
                Array(subviews[start..<min(start + 2, subviews.count)])
            }
            VStack(spacing: rowSpacing) {
                ForEach(rows.indices, id: \.self) { index in
                    if index > 0, surfaceStyle == .hairline {
                        gridLine.frame(height: 1)
                    }
                    HStack(spacing: columnSpacing) {
                        rows[index][0]
                            .environment(\.tileGridColumn, .leading)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        if surfaceStyle == .hairline {
                            gridLine.frame(width: 1)
                        }
                        if rows[index].count > 1 {
                            rows[index][1]
                                .environment(\.tileGridColumn, .trailing)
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

    private var gridLine: some View {
        GravityColor.gridLine
    }

    private var rowSpacing: CGFloat {
        switch surfaceStyle {
        case .boxes, .cornerMarks: GravitySpacing.tileGap
        case .hairline: 0
        case .accentStroke: GravitySpacing.large
        }
    }

    private var columnSpacing: CGFloat {
        switch surfaceStyle {
        case .boxes, .cornerMarks: GravitySpacing.tileGap
        case .hairline: 0
        case .accentStroke: GravitySpacing.large
        }
    }
}

import SwiftUI

/// Dashboard-Kachel nach Referenz 2 (design.md, Abschnitt 3.2):
/// Titel mit Pfeil, großer Wert, Untertitel bzw. Bewertung und Mini-Chart unten.
public struct GravityTile<Chart: View>: View {
    private let title: String
    private let value: String
    private let subtitle: String?
    private let subtitleColor: Color?
    private let accent: Color
    private let showsDisclosure: Bool
    private let chart: Chart

    @Environment(\.isInTileGrid) private var isInTileGrid

    /// - Parameters:
    ///   - accent: Datenkategorie der Kachel (`GravityColor.Data`, z. B. `.strength`), nie Status oder Aktionsfarbe.
    ///   - subtitleColor: Statusfarbe (`GravityColor.Status`) nur für eine echte Bewertung; sonst sekundäre Textfarbe.
    ///   - showsDisclosure: Pfeil oben rechts, wenn die Kachel zu einer Detailansicht führt.
    public init(
        title: String,
        value: String,
        subtitle: String? = nil,
        subtitleColor: Color? = nil,
        accent: Color,
        showsDisclosure: Bool = true,
        @ViewBuilder chart: () -> Chart
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.subtitleColor = subtitleColor
        self.accent = accent
        self.showsDisclosure = showsDisclosure
        self.chart = chart()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(GravityFont.tileTitle)
                    .foregroundStyle(accent)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: GravitySpacing.xxSmall)
                if showsDisclosure {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }

            Text(value)
                .font(GravityFont.tileValue)
                .foregroundStyle(GravityColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if let subtitle {
                Text(subtitle)
                    .font(GravityFont.tileSubtitle)
                    .foregroundStyle(subtitleColor ?? GravityColor.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: GravitySpacing.xSmall)

            chart
                .frame(height: 44)
                .accessibilityHidden(true)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, minHeight: 156, alignment: .topLeading)
        .modifier(StandaloneTileSurface(isInTileGrid: isInTileGrid))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

public extension GravityTile where Chart == EmptyView {
    /// Kachel ohne Mini-Chart.
    init(
        title: String,
        value: String,
        subtitle: String? = nil,
        subtitleColor: Color? = nil,
        accent: Color,
        showsDisclosure: Bool = true
    ) {
        self.init(
            title: title,
            value: value,
            subtitle: subtitle,
            subtitleColor: subtitleColor,
            accent: accent,
            showsDisclosure: showsDisclosure
        ) {
            EmptyView()
        }
    }
}

/// Im `TileGrid` liefert das Raster die Fläche; allein steht eine Kachel als Karte (Ebene 2) mit Rand.
private struct StandaloneTileSurface: ViewModifier {
    let isInTileGrid: Bool

    func body(content: Content) -> some View {
        if isInTileGrid {
            content
        } else {
            content.panelSurface()
        }
    }
}

#Preview {
    TileGrid {
        GravityTile(title: "Volumen", value: "12.450 kg", subtitle: "+8 % zur Vorwoche", accent: GravityColor.strength) {
            MiniBarChart(values: [8, 10, 9, 12, 11, 13], color: GravityColor.strength)
        }
        GravityTile(
            title: "Gewicht",
            value: "81,6 kg",
            subtitle: "Ziel erreicht",
            subtitleColor: GravityColor.Status.success,
            accent: GravityColor.Data.body
        ) {
            MiniLineChart(values: [82.4, 82.1, 81.9, 82, 81.7, 81.6], comparison: [82, 82, 82, 82, 82, 82], color: GravityColor.body)
        }
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

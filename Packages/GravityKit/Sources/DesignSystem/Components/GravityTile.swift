import SwiftUI

/// Dashboard-Kachel mit Eckmarken (docs/design-system.md, Abschnitt 4):
/// weißer Titel mit Pfeil, großer Wert, Unterzeile (Beschriftung weiß, Bewertung farbig) und Mini-Chart unten.
///
/// Liniendiagramme (`MiniLineChart`) laufen bis an den linken und unteren Kachelrand,
/// Balken und Fortschrittsbalken bleiben im Innenabstand.
public struct GravityTile<Chart: View>: View {
    private let title: String
    private let value: String
    private let subtitle: String?
    private let subtitleColor: Color?
    private let accent: Color
    private let showsDisclosure: Bool
    private let change: MetricTrend?
    private let chart: Chart

    /// - Parameters:
    ///   - accent: Datenkategorie der Kachel (`GravityColor.Data`, z. B. `.strength`), nie Status oder Aktionsfarbe.
    ///     Färbt bei Bevel nicht den Titel, sondern nur das Diagramm; bleibt hier als Kennzeichnung für Barrierefreiheit und Vorschau.
    ///   - subtitleColor: Statusfarbe (`GravityColor.Status`) oder Datenfarbe für eine Einordnung wie „Gut“;
    ///     ohne Farbe ist die Unterzeile eine weiße Beschriftung („Aktive Dauer“).
    ///   - showsDisclosure: Pfeil oben rechts, wenn die Kachel zu einer Detailansicht führt.
    ///   - change: Veränderung als kleine Pille rechts neben dem Wert, z. B. „▲ 1,6 t“.
    public init(
        title: String,
        value: String,
        subtitle: String? = nil,
        subtitleColor: Color? = nil,
        accent: Color,
        showsDisclosure: Bool = true,
        change: MetricTrend? = nil,
        @ViewBuilder chart: () -> Chart
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.subtitleColor = subtitleColor
        self.accent = accent
        self.showsDisclosure = showsDisclosure
        self.change = change
        self.chart = chart()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Spacer(minLength: GravitySpacing.small)

            chart
                .drawOnAppear()
                .frame(height: GravityTileMetrics.chartHeight)
                // Ohne Fläche gibt es keinen Rand, bis zu dem die Linie laufen könnte.
                .environment(\.tileContentInset, 0)
                .accessibilityHidden(true)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, minHeight: GravityTileMetrics.minHeight, alignment: .topLeading)
        // Kein clipShape: die Rundung würde die Eckmarken abschneiden.
        .panelSurface()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(GravityFont.tileTitle)
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: GravitySpacing.xxSmall)
                if showsDisclosure {
                    Image(systemName: "arrow.right")
                        .font(.gravity(.subheadline, weight: .medium))
                        .foregroundStyle(GravityColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }

            HStack(alignment: .center, spacing: GravitySpacing.xSmall) {
                CountUpText(value)
                    .font(GravityFont.tileValue)
                    .foregroundStyle(GravityColor.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let change {
                    ChangePill(trend: change, isCompact: true)
                }
            }

            if let subtitle {
                Text(subtitle)
                    .font(GravityFont.tileSubtitle)
                    .foregroundStyle(subtitleColor ?? GravityColor.textPrimary)
                    .lineLimit(2)
            }
        }
    }
}

/// Maße der Dashboard-Kachel.
enum GravityTileMetrics {
    static let minHeight: CGFloat = 156
    /// Höhe des Diagrammbereichs im Innenabstand. Liniendiagramme wachsen zusätzlich um den Innenabstand nach unten.
    static let chartHeight: CGFloat = 44
}

public extension EnvironmentValues {
    /// Innenabstand der umgebenden Kachel. `MiniLineChart` hebt ihn auf und läuft so bis an den Kachelrand;
    /// außerhalb einer Kachel ist er 0.
    @Entry var tileContentInset: CGFloat = 0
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

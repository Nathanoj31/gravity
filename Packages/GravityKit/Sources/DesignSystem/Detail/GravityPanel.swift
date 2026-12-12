import SwiftUI

/// Ein zusammenhängendes Panel statt vieler einzelner Boxen: Inhalte stehen untereinander
/// und sind nur durch feine Linien getrennt. Optional mit Überschrift und Fußnote.
public struct GravityPanel<Content: View>: View {
    private let title: String?
    private let footer: String?
    private let content: Content
    @Environment(\.surfaceStyle) private var surfaceStyle

    public init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            if let title {
                SectionTitle(title)
            }

            Group(subviews: content) { subviews in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(subviews) { subview in
                        if subview.id != subviews.first?.id {
                            PanelDivider()
                        }
                        subview
                            // Ohne Rahmen laufen die Zeilen bündig mit dem Abschnittstitel.
                            .padding(.horizontal, isFlush ? 0 : GravitySpacing.medium)
                            .padding(.vertical, GravitySpacing.small)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelSurface()

            if let footer {
                Text(footer)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.horizontal, GravitySpacing.xxSmall)
            }
        }
    }

    private var isFlush: Bool {
        surfaceStyle == .hairline || surfaceStyle == .accentStroke
    }
}

/// Feine Trennlinie innerhalb eines Panels, mit Einzug links (ohne Fläche ohne Einzug, etwas heller).
public struct PanelDivider: View {
    @Environment(\.surfaceStyle) private var surfaceStyle

    public init() {}

    public var body: some View {
        Rectangle()
            .fill(surfaceStyle.showsFill ? GravityColor.hairline : GravityColor.gridLine)
            .frame(height: 1)
            .padding(.leading, surfaceStyle.showsFill || surfaceStyle == .cornerMarks ? GravitySpacing.medium : 0)
    }
}

/// Zeile in einem Panel: farbiges Symbol, Titel, Wert rechts.
public struct PanelRow: View {
    private let title: String
    private let value: String
    private let systemImage: String?
    private let color: Color
    private let detail: String?

    public init(_ title: String, value: String, systemImage: String? = nil, color: Color = GravityColor.textSecondary, detail: String? = nil) {
        self.title = title
        self.value = value
        self.systemImage = systemImage
        self.color = color
        self.detail = detail
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.small) {
            if let systemImage {
                PanelIcon(systemImage: systemImage, tint: color)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(GravityColor.textPrimary)
                if let detail {
                    Text(detail)
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            Spacer(minLength: GravitySpacing.xSmall)
            Text(value)
                .font(.gravity(.body, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .fixedSize()
        }
        .lineLimit(2)
        .accessibilityElement(children: .combine)
    }
}

/// Eine Zahl in einem `StatGrid`.
public struct StatItem: Identifiable, Hashable, Sendable {
    public let title: String
    public let value: String
    public let trend: MetricTrend?
    public let detail: String?

    public var id: String { title }

    public init(_ title: String, value: String, trend: MetricTrend? = nil, detail: String? = nil) {
        self.title = title
        self.value = value
        self.trend = trend
        self.detail = detail
    }
}

/// Kennzahlen in zwei Spalten innerhalb eines einzigen Panels, offen ohne Trennlinien (Bevel-Stil).
public struct StatGrid: View {
    private let items: [StatItem]
    private let accent: Color

    public init(_ items: [StatItem], accent: Color = GravityColor.textSecondary) {
        self.items = items
        self.accent = accent
    }

    public var body: some View {
        // Offen wie bei Bevel: eine Fläche, zwei Spalten, keine Linien. Bei ungerader Anzahl bleibt
        // rechts unten einfach Platz statt einer sichtbar leeren Zelle.
        let rows = stride(from: 0, to: items.count, by: 2).map { Array(items[$0..<min($0 + 2, items.count)]) }
        Grid(alignment: .topLeading, horizontalSpacing: GravitySpacing.medium, verticalSpacing: GravitySpacing.large) {
            ForEach(rows.indices, id: \.self) { index in
                GridRow {
                    cell(rows[index][0])
                    if rows[index].count > 1 {
                        cell(rows[index][1])
                    } else {
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    }
                }
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity)
        .panelSurface()
    }

    private func cell(_ item: StatItem) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(item.title)
                .font(GravityFont.metricLabel)
                .foregroundStyle(accent)
            Text(item.value)
                .font(GravityFont.metricValue)
                .foregroundStyle(GravityColor.textPrimary)
                .monospacedDigit()
                .minimumScaleFactor(0.7)
            if let trend = item.trend {
                TrendBadge(trend)
            } else if let detail = item.detail {
                Text(detail)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textTertiary)
                    .lineLimit(2)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 24) {
            StatGrid([
                StatItem("Volumen", value: "12.450 kg", trend: MetricTrend(current: 12_450, previous: 11_200)),
                StatItem("Dauer", value: "1 h 05 min", detail: "Ø 58 min"),
                StatItem("Sätze", value: "18"),
            ], accent: GravityColor.strength)
            GravityPanel("Apple Health", footer: "Aus der Apple-Watch-Aufzeichnung") {
                PanelRow("Ø Herzfrequenz", value: "128 bpm", systemImage: "heart.fill", color: .pink)
                PanelRow("Aktive Energie", value: "412 kcal", systemImage: "flame.fill", color: .orange)
            }
        }
        .padding()
    }
    .background(GravityColor.background)
    .gravityTheme()
}

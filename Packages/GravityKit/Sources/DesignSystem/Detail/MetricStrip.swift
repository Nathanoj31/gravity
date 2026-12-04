import SwiftUI

/// Eine Kennzahl in der Leiste oben in einer Detailansicht, z. B. „Volumen 12.450 kg, +8 %“.
public struct MetricItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let value: String
    public let trend: MetricTrend?
    /// Ersatztext, wenn es keinen Vergleich gibt, z. B. „—“ oder „Rekord“.
    public let note: String?

    public init(id: String, title: String, value: String, trend: MetricTrend? = nil, note: String? = nil) {
        self.id = id
        self.title = title
        self.value = value
        self.trend = trend
        self.note = note
    }
}

/// Waagerecht scrollende Kennzahl-Karten. Die gewählte Karte bestimmt, was das Diagramm darunter zeigt.
///
/// Die Leiste läuft bis an den Bildschirmrand; im seitlich eingerückten Inhalt einer Detailansicht
/// gleicht sie den Rand mit `fullBleed()` aus.
public struct MetricStrip: View {
    private let items: [MetricItem]
    @Binding private var selection: MetricItem.ID

    public init(items: [MetricItem], selection: Binding<MetricItem.ID>) {
        self.items = items
        _selection = selection
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GravitySpacing.small) {
                ForEach(items) { item in
                    card(item)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, GravitySpacing.screenHorizontal, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .sensoryFeedback(.selection, trigger: selection)
        .fullBleed()
    }

    private func card(_ item: MetricItem) -> some View {
        let isSelected = item.id == selection
        return Button {
            withAnimation(.snappy) { selection = item.id }
        } label: {
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                Text(item.title)
                    .font(GravityFont.metricLabel)
                    .foregroundStyle(GravityColor.textSecondary)
                Text(item.value)
                    .font(GravityFont.metricValue)
                    .foregroundStyle(GravityColor.textPrimary)
                    .monospacedDigit()
                if let trend = item.trend {
                    TrendBadge(trend)
                } else {
                    Text(item.note ?? "—")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, GravitySpacing.medium)
            .padding(.vertical, GravitySpacing.small)
            .frame(minWidth: 140, alignment: .leading)
            .background(
                isSelected ? GravityColor.surfaceElevated : GravityColor.surface.opacity(0.55),
                in: .rect(cornerRadius: GravityRadius.tile, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                    .strokeBorder(isSelected ? GravityColor.textTertiary : GravityColor.hairline, lineWidth: 1)
            }
            .contentShape(.rect(cornerRadius: GravityRadius.tile))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

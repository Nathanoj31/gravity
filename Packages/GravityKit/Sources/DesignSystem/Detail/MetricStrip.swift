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

/// Kennzahl-Karten in zwei Spalten, alle auf einen Blick. Die gewählte Karte (weißer Rand) bestimmt,
/// was das Diagramm darunter zeigt. Titel links, Veränderung rechts daneben, darunter der Wert.
public struct MetricStrip: View {
    private let items: [MetricItem]
    @Binding private var selection: MetricItem.ID

    public init(items: [MetricItem], selection: Binding<MetricItem.ID>) {
        self.items = items
        _selection = selection
    }

    public var body: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: GravitySpacing.small), GridItem(.flexible(), spacing: GravitySpacing.small)],
            spacing: GravitySpacing.small
        ) {
            ForEach(items) { item in
                card(item)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func card(_ item: MetricItem) -> some View {
        let isSelected = item.id == selection
        return Button {
            withAnimation(.snappy) { selection = item.id }
        } label: {
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xxSmall) {
                    Text(item.title)
                        .font(GravityFont.metricLabel)
                        .foregroundStyle(GravityColor.textSecondary)
                    Spacer(minLength: 0)
                    if let trend = item.trend {
                        Text(trend.text)
                            .font(.gravity(.caption, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(trend.color)
                    } else if let note = item.note {
                        Text(note)
                            .font(.gravity(.caption, weight: .semibold))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                }
                Text(item.value)
                    .font(GravityFont.metricValue)
                    .foregroundStyle(GravityColor.textPrimary)
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
            }
            .lineLimit(1)
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, GravitySpacing.small)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? GravityColor.surfaceElevated : GravityColor.surface,
                in: .rect(cornerRadius: GravityRadius.tile, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                    .strokeBorder(isSelected ? GravityColor.textPrimary : GravityColor.hairline, lineWidth: isSelected ? 1.5 : 1)
            }
            .contentShape(.rect(cornerRadius: GravityRadius.tile))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

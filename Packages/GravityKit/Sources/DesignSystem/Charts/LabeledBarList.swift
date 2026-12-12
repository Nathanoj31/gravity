import SwiftUI

/// Ein Balken mit Beschriftung links und Wert rechts, optional mit Strich für den Vergleichswert.
public struct LabeledBar: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let value: String
    /// Anteil am größten Wert der Liste, 0…1.
    public let fraction: Double
    public let color: Color
    /// Vergleichswert (z. B. der Zeitraum davor) als Anteil 0…1; `nil` zeichnet keinen Strich.
    public let comparisonFraction: Double?

    public init(id: String, label: String, value: String, fraction: Double, color: Color, comparisonFraction: Double? = nil) {
        self.id = id
        self.label = label
        self.value = value
        self.fraction = fraction
        self.color = color
        self.comparisonFraction = comparisonFraction
    }
}

/// Waagerechte Balken: Name und Wert stehen in einer Zeile über dem Balken, damit nichts gequetscht,
/// abgeschnitten oder vom Balken überdeckt wird. Für Listen mit Namen (z. B. Sätze je Muskel)
/// statt eines Diagramms mit Achsenbeschriftungen, die mit den Balken kollidieren können.
public struct LabeledBarList: View {
    private let rows: [LabeledBar]

    public init(rows: [LabeledBar]) {
        self.rows = rows
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                        Text(row.label)
                            .font(.gravity(.subheadline))
                            .foregroundStyle(GravityColor.textPrimary)
                            .lineLimit(2)
                        Spacer(minLength: GravitySpacing.xSmall)
                        Text(row.value)
                            .font(.gravity(.subheadline, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                            .fixedSize()
                    }
                    bar(row)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(row.label), \(row.value)")
            }
        }
    }

    private func bar(_ row: LabeledBar) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(GravityColor.surfaceElevated)
                    .frame(height: 8)
                if row.fraction > 0 {
                    Capsule()
                        .fill(row.color)
                        .frame(width: max(width * Self.clamped(row.fraction), 8), height: 8)
                }
                if let comparison = row.comparisonFraction {
                    Capsule()
                        .fill(GravityColor.textTertiary)
                        .frame(width: 3, height: 14)
                        .offset(x: min(max(width * Self.clamped(comparison) - 1.5, 0), width - 3))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: row.comparisonFraction == nil ? 8 : 14)
    }

    private static func clamped(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

#Preview {
    LabeledBarList(rows: [
        LabeledBar(id: "a", label: "Brust", value: "8", fraction: 1, color: GravityColor.Data.strength, comparisonFraction: 0.6),
        LabeledBar(id: "b", label: "Vordere Schulter", value: "4", fraction: 0.5, color: GravityColor.Data.strength),
        LabeledBar(id: "c", label: "Quads", value: "5", fraction: 0.625, color: GravityColor.Data.body, comparisonFraction: 0.9),
    ])
    .padding()
    .background(GravityColor.surface)
}

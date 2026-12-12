import SwiftUI

/// Legenden-Eintrag über einem Diagramm: kurzes Linienstück in der Farbe der Linie und Text daneben,
/// z. B. „Ø 30 T 62,4 kg“ für eine gestrichelte Durchschnittslinie.
///
/// Beschriftungen von Hilfslinien gehören hierhin statt als Text auf die Linie im Diagramm,
/// wo sie Balken oder Werte überdecken würden.
public struct ChartLegendItem: View {
    private let title: String
    private let color: Color
    private let isDashed: Bool

    public init(_ title: String, color: Color, isDashed: Bool = true) {
        self.title = title
        self.color = color
        self.isDashed = isDashed
    }

    public var body: some View {
        HStack(spacing: 6) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1))
                path.addLine(to: CGPoint(x: 16, y: 1))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: isDashed ? [2, 4] : []))
            .frame(width: 16, height: 2)
            Text(title)
                .font(.gravity(.caption, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    VStack(alignment: .leading) {
        ChartLegendItem("Ø 30 T 62,4 kg", color: GravityColor.Data.body)
        ChartLegendItem("Ziel 100 kg", color: GravityColor.Data.records)
    }
    .padding()
    .background(GravityColor.surface)
}

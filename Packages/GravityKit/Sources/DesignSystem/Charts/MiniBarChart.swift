import Charts
import SwiftUI

/// Mini-Balkendiagramm für Kacheln. Der letzte Balken (aktueller Zeitraum) ist hervorgehoben.
public struct MiniBarChart: View {
    private let points: [ChartPoint]
    private let color: Color

    public init(values: [Double], color: Color) {
        self.points = ChartPoint.indexed(values)
        self.color = color
    }

    public var body: some View {
        Chart(points) { point in
            BarMark(
                x: .value("Index", point.index),
                y: .value("Wert", point.value),
                width: .ratio(0.6)
            )
            .foregroundStyle(point.index == points.last?.index ? color : color.opacity(0.35))
            .cornerRadius(3)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }
}

#Preview {
    MiniBarChart(values: [3, 5, 4, 6, 2, 7], color: GravityColor.cardio)
        .frame(width: 160, height: 44)
        .padding()
        .background(GravityColor.surface)
}

import Charts
import SwiftUI

/// Mini-Balkendiagramm mit eigener Farbe je Balken, z. B. Zeit in den Pulszonen 1 bis 5.
/// Leere Balken bleiben als dünne Linie sichtbar, damit die Reihenfolge erkennbar ist.
public struct MiniColumnChart: View {
    private let points: [ChartPoint]
    private let colors: [Color]

    public init(values: [Double], colors: [Color]) {
        self.points = ChartPoint.indexed(values)
        self.colors = colors
    }

    public var body: some View {
        let maximum = max(points.map(\.value).max() ?? 0, 1)
        Chart(points) { point in
            BarMark(
                x: .value("Index", point.index),
                y: .value("Wert", max(point.value, maximum * 0.02)),
                width: .ratio(0.75)
            )
            .foregroundStyle(point.index < colors.count ? colors[point.index] : GravityColor.Data.comparison)
            .cornerRadius(2)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: 0...maximum)
    }
}

#Preview {
    MiniColumnChart(values: [600, 1_800, 400, 120, 0], colors: GravityColor.Data.heartRateZones)
        .frame(width: 160, height: 44)
        .padding()
        .background(GravityColor.surface)
}

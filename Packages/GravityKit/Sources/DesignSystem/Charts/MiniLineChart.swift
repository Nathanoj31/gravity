import Charts
import SwiftUI

/// Mini-Liniendiagramm für Kacheln: Linie mit hervorgehobenem Endpunkt
/// und optionaler grauer Vergleichslinie (design.md, Abschnitt 3.2).
public struct MiniLineChart: View {
    private let points: [ChartPoint]
    private let comparison: [ChartPoint]
    private let color: Color

    public init(values: [Double], comparison: [Double] = [], color: Color) {
        self.points = ChartPoint.indexed(values)
        self.comparison = ChartPoint.indexed(comparison)
        self.color = color
    }

    public var body: some View {
        Chart {
            ForEach(comparison) { point in
                LineMark(
                    x: .value("Index", point.index),
                    y: .value("Vergleich", point.value),
                    series: .value("Reihe", "Vergleich")
                )
                .foregroundStyle(GravityColor.muted)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }

            ForEach(points) { point in
                LineMark(
                    x: .value("Index", point.index),
                    y: .value("Wert", point.value),
                    series: .value("Reihe", "Wert")
                )
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.catmullRom)
            }

            if let last = points.last {
                PointMark(x: .value("Index", last.index), y: .value("Wert", last.value))
                    .foregroundStyle(color)
                    .symbolSize(60)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: ChartPoint.paddedDomain(points + comparison))
    }
}

#Preview {
    MiniLineChart(values: [3, 4, 3.5, 5, 4.6, 6], comparison: [4, 4, 4, 4, 4, 4], color: GravityColor.strength)
        .frame(width: 160, height: 44)
        .padding()
        .background(GravityColor.surface)
}

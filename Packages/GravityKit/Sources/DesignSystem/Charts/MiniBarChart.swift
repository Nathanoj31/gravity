import Charts
import SwiftUI

/// Mini-Balkendiagramm für Kacheln. Der letzte Balken (aktueller Zeitraum) ist hervorgehoben.
/// Leere Zeiträume stehen als kurzer grauer Stummel da (Design-Review 15.12.2026, Variante 3B):
/// So bleibt die Kachel auch mit wenigen Werten gefüllt und man sieht, wie viele Zeiträume das Diagramm zeigt.
public struct MiniBarChart: View {
    private let points: [ChartPoint]
    private let color: Color
    /// Oberes Ende der Skala; mindestens 1, damit Stummel ohne jeden Wert nicht die volle Höhe bekommen.
    private let maximum: Double

    public init(values: [Double], color: Color) {
        self.points = ChartPoint.indexed(values)
        self.color = color
        self.maximum = (values.max().map { max($0, 0) } ?? 0).nonZero
    }

    /// Höhe eines Stummels für 0.
    private var stubHeight: Double { maximum * 0.08 }

    public var body: some View {
        Chart(points) { point in
            let isEmpty = point.value <= 0
            BarMark(
                x: .value("Index", point.index),
                y: .value("Wert", isEmpty ? stubHeight : point.value),
                width: .ratio(0.6)
            )
            .foregroundStyle(barColor(point, isEmpty: isEmpty))
            .cornerRadius(4)
        }
        .chartYScale(domain: 0...maximum)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }

    private func barColor(_ point: ChartPoint, isEmpty: Bool) -> Color {
        if isEmpty { return GravityColor.Data.comparison }
        return point.index == points.last?.index ? color : color.opacity(0.4)
    }
}

private extension Double {
    /// 1 statt 0, damit Stummel auch ohne jeden Wert eine Höhe haben.
    var nonZero: Double { self > 0 ? self : 1 }
}

#Preview {
    MiniBarChart(values: [3, 5, 4, 6, 2, 7], color: GravityColor.cardio)
        .frame(width: 160, height: 44)
        .padding()
        .background(GravityColor.surface)
}

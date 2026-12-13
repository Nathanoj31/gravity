import Charts
import SwiftUI

/// Mini-Liniendiagramm für Kacheln: leuchtende Linie mit Orbit-Endpunkt (Design-Runde 4, 7B) und
/// optionaler grauer Vergleichslinie (docs/design-system.md, Abschnitt 4).
/// Der Endpunkt sitzt immer am rechten Ende; eine längere Vergleichsreihe wird auf die Länge von `values` gekürzt.
///
/// In einer `GravityTile` läuft das Diagramm bis an den linken, rechten und unteren Rand der Kachel;
/// rechts bleibt Platz für den Endpunkt.
public struct MiniLineChart: View {
    private let points: [ChartPoint]
    private let comparison: [ChartPoint]
    private let color: Color

    @Environment(\.tileContentInset) private var tileInset

    public init(values: [Double], comparison: [Double] = [], color: Color) {
        self.points = ChartPoint.indexed(values)
        // Die Vergleichslinie endet dort, wo die eigene Linie endet: Der leuchtende Endpunkt
        // (aktueller Wert) liegt so immer ganz rechts und nie mitten im Diagramm.
        self.comparison = ChartPoint.indexed(Array(comparison.prefix(max(values.count, 1))))
        self.color = color
    }

    public var body: some View {
        let domain = ChartPoint.paddedDomain(points + comparison, paddingFraction: 0.2, bottomFraction: 0.7)
        Chart {
            ForEach(comparison) { point in
                LineMark(
                    x: .value("Index", point.index),
                    y: .value("Vergleich", point.value),
                    series: .value("Reihe", "Vergleich")
                )
                .foregroundStyle(GravityColor.Data.comparison)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }

            ForEach(LineGlowLayer.allCases) { layer in
                ForEach(points) { point in
                    LineMark(
                        x: .value("Index", point.index),
                        y: .value("Wert", point.value),
                        series: .value("Reihe", layer.series)
                    )
                    .foregroundStyle(layer.color(for: color))
                    .lineStyle(StrokeStyle(lineWidth: layer.lineWidth, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                }
            }

            if let last = points.last {
                PointMark(x: .value("Index", last.index), y: .value("Wert", last.value))
                    .symbol { GlowingEndpoint(color: color) }
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: domain)
        .chartXScale(range: .plotDimension(startPadding: 0, endPadding: tileInset + GlowingEndpoint.radius))
        .padding(EdgeInsets(top: 0, leading: -tileInset, bottom: -tileInset, trailing: -tileInset))
    }
}

/// Schichten einer leuchtenden Linie (7B): zwei breite, blasse Linien als Schein unter einer hellen Kernlinie.
/// Ohne Weichzeichner, damit die Schichten in Swift Charts genau übereinander liegen.
enum LineGlowLayer: CaseIterable, Identifiable {
    case outer
    case inner
    case core

    var id: Self { self }

    var series: String {
        switch self {
        case .outer: "Schein außen"
        case .inner: "Schein innen"
        case .core: "Wert"
        }
    }

    var lineWidth: CGFloat {
        switch self {
        case .outer: 9
        case .inner: 5
        case .core: 2.2
        }
    }

    func color(for color: Color) -> Color {
        switch self {
        case .outer: color.opacity(0.12)
        case .inner: color.opacity(0.3)
        case .core: color.mix(with: .white, by: 0.3)
        }
    }
}

/// Endpunkt einer Linie als kleiner Orbit (7B): weißer Punkt mit Ring in der Linienfarbe und leichtem Schein.
/// Für alle Liniendiagramme (Kacheln und `DetailChart`), damit der aktuelle Wert überall gleich aussieht.
public struct GlowingEndpoint: View {
    static let radius: CGFloat = 11

    private let color: Color

    public init(color: Color) {
        self.color = color
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.25))
                .frame(width: Self.radius * 2, height: Self.radius * 2)
                .blur(radius: 5)
            Circle()
                .stroke(color.opacity(0.7), lineWidth: 1.3)
                .frame(width: 17, height: 17)
            Circle()
                .fill(.white)
                .frame(width: 7, height: 7)
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    GravityTile(title: "Gewicht", value: "81,6 kg", subtitle: "Ø 30 T", accent: GravityColor.Data.body) {
        MiniLineChart(values: [3, 4, 3.5, 5, 4.6, 6], comparison: [4, 4.2, 4.4, 4.8, 5.2, 5.5], color: GravityColor.Data.body)
    }
    .frame(width: 180)
    .padding()
    .background(GravityColor.background)
}

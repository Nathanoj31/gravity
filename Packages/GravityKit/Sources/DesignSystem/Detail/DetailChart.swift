import Charts
import SwiftUI

/// Datenpunkt eines Detail-Diagramms.
public struct DetailChartPoint: Identifiable, Hashable, Sendable {
    public let date: Date
    public let value: Double

    public var id: Date { date }

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

/// Darstellung eines Detail-Diagramms.
public enum DetailChartStyle: Sendable {
    /// Linie mit Fläche darunter und leuchtendem Endpunkt, z. B. Körpergewicht oder 1RM.
    case line
    /// Balken je Zeitabschnitt, z. B. Volumen pro Woche.
    case bar
}

/// Großes Diagramm für Detailansichten: Achse rechts, feine Rasterlinien, Durchschnitt als
/// gepunktete Linie mit Beschriftung und optional der vorherige Zeitraum als graue Vergleichslinie.
/// Antippen oder Ziehen zeigt den Wert eines Punkts.
///
/// Linien-Diagramme beginnen nicht bei 0, sondern passen die Y-Achse eng an die Werte an,
/// damit kleine Veränderungen wie beim Körpergewicht sichtbar werden. Balken beginnen immer bei 0.
public struct DetailChart: View {
    private let points: [DetailChartPoint]
    private let comparison: [DetailChartPoint]
    private let style: DetailChartStyle
    private let color: Color
    private let domain: DateInterval?
    private let bucket: Calendar.Component
    private let showsAverage: Bool
    private let averageTitle: String
    private let format: (Double) -> String

    @State private var selectedDate: Date?

    /// - Parameters:
    ///   - comparison: Werte des vorherigen Zeitraums, bereits auf die Daten des aktuellen verschoben.
    ///   - domain: Sichtbarer Zeitraum; ohne Angabe passt er sich den Punkten an.
    ///   - bucket: Breite eines Balkens und Format der Achsenbeschriftung (Tag, Woche, Monat).
    ///   - averageTitle: Beschriftung vor dem Durchschnitt, z. B. `Ø 30 T`, damit klar ist, worüber gemittelt wird.
    ///   - format: Formatiert Werte für Durchschnitt und Auswahl, z. B. `{ GravityFormat.weight($0) }`.
    public init(
        points: [DetailChartPoint],
        comparison: [DetailChartPoint] = [],
        style: DetailChartStyle = .line,
        color: Color,
        domain: DateInterval? = nil,
        bucket: Calendar.Component = .day,
        showsAverage: Bool = true,
        averageTitle: String = "Ø",
        format: @escaping (Double) -> String = { GravityFormat.number($0, maxFractionDigits: 1) }
    ) {
        self.points = points.sorted { $0.date < $1.date }
        self.comparison = comparison.sorted { $0.date < $1.date }
        self.style = style
        self.color = color
        self.domain = domain
        self.bucket = bucket
        self.showsAverage = showsAverage
        self.averageTitle = averageTitle
        self.format = format
    }

    public var body: some View {
        chart
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                        .foregroundStyle(GravityColor.hairline)
                    AxisValueLabel()
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                    AxisValueLabel(format: axisFormat, centered: style == .bar)
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .chartLegend(.hidden)
            .chartXSelection(value: $selectedDate)
            .modifier(DomainModifier(domain: domain))
            .modifier(ValueDomainModifier(domain: valueDomain))
            .overlay {
                if points.isEmpty {
                    Text("Keine Daten in diesem Zeitraum")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .animation(.snappy, value: points)
    }

    private var chart: some View {
        Chart {
            if showsAverage, let average = Self.average(of: points) {
                RuleMark(y: .value("Durchschnitt", average))
                    .foregroundStyle(color.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                    .annotation(position: .top, alignment: .leading, spacing: 4) {
                        Text("\(averageTitle) \(format(average))")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.background)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(color, in: .capsule)
                    }
            }

            ForEach(comparison) { point in
                LineMark(
                    x: .value("Datum", point.date),
                    y: .value("Vorher", point.value),
                    series: .value("Reihe", "Vorher")
                )
                .foregroundStyle(GravityColor.muted)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)
            }

            switch style {
            case .line:
                ForEach(points) { point in
                    AreaMark(
                        x: .value("Datum", point.date),
                        yStart: .value("Basis", valueDomain?.lowerBound ?? 0),
                        yEnd: .value("Wert", point.value)
                    )
                        .foregroundStyle(
                            LinearGradient(colors: [color.opacity(0.32), color.opacity(0)], startPoint: .top, endPoint: .bottom)
                        )
                        .interpolationMethod(.monotone)
                    LineMark(
                        x: .value("Datum", point.date),
                        y: .value("Wert", point.value),
                        series: .value("Reihe", "Wert")
                    )
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
                }
                if let last = points.last {
                    PointMark(x: .value("Datum", last.date), y: .value("Wert", last.value))
                        .symbol {
                            Circle()
                                .fill(color)
                                .frame(width: 12, height: 12)
                                .overlay(Circle().stroke(GravityColor.textPrimary.opacity(0.9), lineWidth: 2))
                                .shadow(color: color.opacity(0.8), radius: 8)
                        }
                }
            case .bar:
                ForEach(points) { point in
                    BarMark(
                        x: .value("Datum", point.date, unit: bucket),
                        y: .value("Wert", point.value),
                        width: .ratio(0.62)
                    )
                    .foregroundStyle(
                        LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                    )
                    .cornerRadius(5)
                    .opacity(selectedPoint == nil || selectedPoint == point ? 1 : 0.45)
                }
            }

            if let selectedPoint {
                RuleMark(x: .value("Auswahl", selectedPoint.date, unit: style == .bar ? bucket : .second))
                    .foregroundStyle(GravityColor.textTertiary)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        selectionLabel(selectedPoint)
                    }
            }
        }
    }

    private func selectionLabel(_ point: DetailChartPoint) -> some View {
        VStack(spacing: 2) {
            Text(format(point.value))
                .font(.subheadline.bold())
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
            Text(point.date, format: axisFormat)
                .font(.caption2)
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: 10, style: .continuous))
    }

    /// Der Punkt, der dem angetippten Datum am nächsten liegt.
    private var selectedPoint: DetailChartPoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    private var axisFormat: Date.FormatStyle {
        switch bucket {
        case .month, .year: .dateTime.month(.abbreviated)
        default: .dateTime.day().month(.abbreviated)
        }
    }

    /// Enger Wertebereich der Y-Achse für Linien; `nil` für Balken oder ohne Punkte (dann ab 0).
    private var valueDomain: ClosedRange<Double>? {
        guard style == .line else { return nil }
        return Self.valueDomain(for: (points + comparison).map(\.value))
    }

    /// Wertebereich mit etwas Luft über und unter den Werten, z. B. 61,8…64,2 für Gewichte um 63 kg.
    /// Bleibt nicht negativ, wenn alle Werte es nicht sind.
    nonisolated public static func valueDomain(for values: [Double]) -> ClosedRange<Double>? {
        guard let low = values.min(), let high = values.max() else { return nil }
        let span = high - low
        let padding = span > 0 ? span * 0.25 : max(abs(high) * 0.02, 1)
        let lower = low >= 0 ? max(low - padding, 0) : low - padding
        return lower...(high + padding)
    }

    /// Durchschnitt der Werte oder `nil` ohne Punkte.
    nonisolated public static func average(of points: [DetailChartPoint]) -> Double? {
        guard !points.isEmpty else { return nil }
        return points.reduce(0) { $0 + $1.value } / Double(points.count)
    }
}

/// Setzt den sichtbaren Zeitraum nur, wenn einer angegeben ist.
private struct DomainModifier: ViewModifier {
    let domain: DateInterval?

    func body(content: Content) -> some View {
        if let domain {
            content.chartXScale(domain: domain.start...domain.end)
        } else {
            content
        }
    }
}

/// Setzt den Wertebereich der Y-Achse nur, wenn einer angegeben ist.
private struct ValueDomainModifier: ViewModifier {
    let domain: ClosedRange<Double>?

    func body(content: Content) -> some View {
        if let domain {
            content.chartYScale(domain: domain)
        } else {
            content
        }
    }
}

#Preview {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    let values: [Double] = [82.4, 82.1, 81.9, 82.3, 81.7, 81.6, 81.2, 81.4]
    let points = values.enumerated().map { index, value in
        DetailChartPoint(date: calendar.date(byAdding: .day, value: (index - values.count + 1) * 4, to: today) ?? today, value: value)
    }
    return VStack(spacing: 24) {
        DetailChart(points: points, color: GravityColor.body) { GravityFormat.weight($0) }
            .frame(height: 220)
        DetailChart(points: points, style: .bar, color: GravityColor.strength, bucket: .day)
            .frame(height: 180)
    }
    .padding()
    .background(GravityColor.hero)
    .gravityTheme()
}

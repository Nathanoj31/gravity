import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Verlauf einer Messreihe: großer Wert, Diagramm mit Zeitraum und Vergleich zum vorherigen Zeitraum,
/// Kennzahlen und alle Einträge (BO-01, BO-02).
/// Beim Körpergewicht zeigt das Diagramm den gleitenden 7-Tage-Durchschnitt; die große Zahl bleibt der letzte Messwert.
struct MeasurementHistoryView: View {
    let series: MeasurementSeries
    let repository: any BodyMeasurementRepository
    let onChange: @MainActor () -> Void

    @Query(GravityQueries.bodyMeasurements) private var all: [BodyMeasurement]
    @State private var editing: MeasurementEntry?
    @State private var errorMessage: String?
    @State private var range = TimeRangeSelection(range: .quarter)

    /// Einträge der Reihe, älteste zuerst; doppelte Werte (gleicher Wert zur gleichen Zeit aus zwei Apps) nur einmal.
    private var entries: [BodyMeasurement] {
        MeasurementDuplicates.unique(all.filter { series.contains($0) }, value: \.value, date: \.date)
    }

    private var showsTrend: Bool {
        series == .kind(.bodyWeight)
    }

    var body: some View {
        SkeletonGate(.detail, title: series.title) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let entries = entries
        let points = chartPoints(entries)
        let split = range.split(points)
        DetailScreen(series.title) {
            if entries.isEmpty {
                PanelEmptyState(
                    "Noch keine Werte",
                    message: "Tippe oben rechts auf +, um den ersten Wert einzutragen.",
                    systemImage: "ruler",
                    tint: GravityColor.body,
                    isFramed: false
                )
            } else {
                header(current: entries.last?.value, shown: split.current)
                DetailChart(
                    points: split.current,
                    comparison: split.previous,
                    color: GravityColor.body,
                    domain: range.range == .all ? nil : range.interval(),
                    bucket: range.range.bucket
                ) { series.format($0) }
                .frame(height: 230)
                TimeRangeBar(selection: $range)
                if range.range.isShiftable {
                    Text("Graue Linie: der Zeitraum davor")
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
        } content: {
            if !entries.isEmpty {
                StatGrid(stats(shown: split.current, previous: split.previous), accent: GravityColor.body)
                list(entries)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Wert hinzufügen", systemImage: "plus") {
                    editing = MeasurementEntry(series: series, value: entries.last?.value)
                }
            }
        }
        .sheet(item: $editing) { entry in
            MeasurementEntrySheet(entry: entry) { result in
                save(result)
            }
        }
        .errorAlert($errorMessage)
    }

    // MARK: - Daten

    /// Beim Körpergewicht der geglättete Trend, sonst die Einträge selbst.
    private func chartPoints(_ entries: [BodyMeasurement]) -> [DetailChartPoint] {
        let values = entries.map { DatedValue(date: $0.date, value: $0.value) }
        let shown = showsTrend ? BodyWeightTrend().smoothed(values) : values
        return shown.map { DetailChartPoint(date: $0.date, value: $0.value) }
    }

    // MARK: - Abschnitte

    /// Große Zahl = zuletzt gemessener Wert, auch beim Körpergewicht (nicht der geglättete Trend).
    private func header(current: Double?, shown: [DetailChartPoint]) -> some View {
        let change: Double? = if let first = shown.first, let last = shown.last { last.value - first.value } else { nil }
        return DetailHeader(
            value: current.map { series.format($0) } ?? "–",
            caption: "\(String(localized: "Aktuell")) · \(GravityFormat.dateRange(range.interval()))",
            change: change.map { difference in
                MetricTrend(
                    text: series.formatChange(difference),
                    direction: abs(difference) < 1e-9 ? .unchanged : (difference > 0 ? .increase : .decrease),
                    isImprovement: nil
                )
            },
            changeCaption: String(localized: "im Zeitraum")
        )
    }

    private func stats(shown: [DetailChartPoint], previous: [DetailChartPoint]) -> [StatItem] {
        let values = shown.map(\.value)
        let average = DetailChart.average(of: shown)
        let previousAverage = DetailChart.average(of: previous)
        var items: [StatItem] = []
        if let average {
            items.append(StatItem(
                "Durchschnitt",
                value: series.format(average),
                trend: previousAverage.flatMap { before in
                    MetricTrend(current: average, previous: before, higherIsBetter: nil) { series.format($0) }
                }
            ))
        }
        if let first = shown.first, let last = shown.last {
            items.append(StatItem(
                "Veränderung",
                value: series.formatChange(last.value - first.value),
                detail: GravityFormat.dateRange(range.interval())
            ))
        }
        if let low = values.min() {
            items.append(StatItem("Tiefster Wert", value: series.format(low)))
        }
        if let high = values.max() {
            items.append(StatItem("Höchster Wert", value: series.format(high)))
        }
        return items
    }

    private func list(_ entries: [BodyMeasurement]) -> some View {
        GravityPanel("Einträge", footer: "Tippen zum Bearbeiten, lange drücken zum Löschen.") {
            ForEach(entries.reversed()) { measurement in
                Button {
                    editing = MeasurementEntry(series: series, measurement: measurement)
                } label: {
                    HStack {
                        Text(GravityFormat.day(measurement.date))
                            .foregroundStyle(GravityColor.textPrimary)
                        if measurement.healthKitID != nil {
                            Image(systemName: "heart.fill")
                                .font(.gravity(.caption2))
                                .foregroundStyle(GravityColor.textSecondary)
                                .accessibilityLabel("Mit Apple Health abgeglichen")
                        }
                        Spacer()
                        Text(series.format(measurement.value))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) { delete(measurement) }
                }
            }
        }
    }

    // MARK: - Aktionen

    private func save(_ entry: MeasurementEntry) {
        guard let value = entry.value else { return }
        do {
            if let measurement = entry.measurement {
                try repository.update(measurement, value: value, date: entry.date)
            } else {
                try repository.add(series.kind, value: value, at: entry.date, customName: series.customName, healthKitID: nil)
            }
            onChange()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ measurement: BodyMeasurement) {
        do {
            try repository.delete(measurement)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

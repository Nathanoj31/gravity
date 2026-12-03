import Charts
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Verlauf einer Messreihe: Diagramm, Veränderung und alle Einträge (BO-01, BO-02).
/// Beim Körpergewicht zeigt das Diagramm zusätzlich den gleitenden 7-Tage-Durchschnitt.
struct MeasurementHistoryView: View {
    let series: MeasurementSeries
    let repository: any BodyMeasurementRepository
    let onChange: @MainActor () -> Void

    @Query(GravityQueries.bodyMeasurements) private var all: [BodyMeasurement]
    @State private var editing: MeasurementEntry?
    @State private var errorMessage: String?

    private var entries: [BodyMeasurement] {
        all.filter { series.contains($0) }
    }

    private var showsTrend: Bool {
        series == .kind(.bodyWeight)
    }

    var body: some View {
        let entries = entries
        GravityScreen(series.title) {
            if entries.isEmpty {
                ContentUnavailableView(
                    "Noch keine Werte",
                    systemImage: "ruler",
                    description: Text("Tippe oben rechts auf +, um den ersten Wert einzutragen.")
                )
                .padding(.top, GravitySpacing.xLarge)
            } else {
                summary(entries)
                chart(entries)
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

    // MARK: - Abschnitte

    private func summary(_ entries: [BodyMeasurement]) -> some View {
        let values = entries.map { DatedValue(date: $0.date, value: $0.value) }
        let trend = BodyWeightTrend()
        let current = showsTrend ? trend.smoothed(values).last?.value : entries.last?.value
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(showsTrend ? "Trend (7 Tage)" : "Aktuell")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
                Text(current.map { series.format($0) } ?? "–")
                    .font(GravityFont.tileValue)
                    .monospacedDigit()
            }
            Spacer()
            if let change = trend.change(values, overDays: 30) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("30 Tage")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                    Text(series.formatChange(change))
                        .font(.headline)
                        .monospacedDigit()
                }
            }
        }
    }

    private func chart(_ entries: [BodyMeasurement]) -> some View {
        let values = entries.map { DatedValue(date: $0.date, value: $0.value) }
        let smoothed = showsTrend ? BodyWeightTrend().smoothed(values) : []
        let all = values.map(\.value) + smoothed.map(\.value)
        let low = all.min() ?? 0
        let high = all.max() ?? 1
        let padding = max((high - low) * 0.15, 0.5)
        return Chart {
            ForEach(values, id: \.date) { point in
                PointMark(x: .value("Datum", point.date), y: .value("Wert", point.value))
                    .foregroundStyle(showsTrend ? GravityColor.muted : GravityColor.body)
                    .symbolSize(showsTrend ? 20 : 36)
                if !showsTrend {
                    LineMark(x: .value("Datum", point.date), y: .value("Wert", point.value))
                        .foregroundStyle(GravityColor.body)
                }
            }
            ForEach(smoothed, id: \.date) { point in
                LineMark(x: .value("Datum", point.date), y: .value("Trend", point.value))
                    .foregroundStyle(GravityColor.body)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.catmullRom)
            }
        }
        .chartYScale(domain: (low - padding)...(high + padding))
        .frame(height: 200)
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityLabel("Verlauf \(series.title)")
    }

    private func list(_ entries: [BodyMeasurement]) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Einträge")
            VStack(spacing: 0) {
                ForEach(entries.reversed()) { measurement in
                    Button {
                        editing = MeasurementEntry(series: series, measurement: measurement)
                    } label: {
                        HStack {
                            Text(GravityFormat.day(measurement.date))
                                .foregroundStyle(GravityColor.textPrimary)
                            if measurement.healthKitID != nil {
                                Image(systemName: "heart.fill")
                                    .font(.caption2)
                                    .foregroundStyle(GravityColor.accentDefault)
                                    .accessibilityLabel("Mit Apple Health abgeglichen")
                            }
                            Spacer()
                            Text(series.format(measurement.value))
                                .monospacedDigit()
                                .foregroundStyle(GravityColor.textSecondary)
                        }
                        .padding(.vertical, GravitySpacing.small)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Löschen", systemImage: "trash", role: .destructive) { delete(measurement) }
                    }
                    Divider().overlay(GravityColor.muted)
                }
            }
            .padding(.horizontal, GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            Text("Tippen zum Bearbeiten, lange drücken zum Löschen.")
                .font(.caption)
                .foregroundStyle(GravityColor.textTertiary)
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

import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import StrengthEngine
import SwiftUI

/// Kopfbereich der Übungs-Detailseite (EX-09, AN-02): Wert, Kennzahl-Leiste, Diagramm und Zeitraum.
struct ExerciseProgressHero: View {
    let exercise: Exercise
    let history: ExerciseHistory
    @Binding var range: TimeRangeSelection
    @Binding var metric: String

    var body: some View {
        if history.sessions.isEmpty {
            PanelEmptyState(
                "Noch kein Verlauf",
                message: "Sobald du die Übung in einem Training abhakst, siehst du hier 1RM und Volumen.",
                systemImage: "chart.xyaxis.line",
                tint: GravityColor.strength,
                isFramed: false
            )
        } else {
            chart
        }
    }

    private var usesWeight: Bool {
        exercise.kind != .cardio && exercise.kind != .duration
    }

    /// Kennzahlen, die das Diagramm zeigen kann.
    private enum ProgressMetric: String, CaseIterable {
        case oneRepMax
        case volume

        var title: String {
            switch self {
            case .oneRepMax: String(localized: "Geschätztes 1RM")
            case .volume: String(localized: "Volumen je Einheit")
            }
        }

        var shortTitle: String {
            switch self {
            case .oneRepMax: String(localized: "1RM")
            case .volume: String(localized: "Volumen")
            }
        }
    }

    private func series(_ metric: ProgressMetric, in history: ExerciseHistory) -> [DetailChartPoint] {
        let values = metric == .oneRepMax ? history.oneRepMaxSeries : history.volumeSeries
        return values.map { DetailChartPoint(date: $0.date, value: $0.value) }
    }

    /// Veränderung vom ersten zum letzten Wert im gewählten Zeitraum; ohne zwei Werte keine.
    private func periodChange(_ points: [DetailChartPoint], metric: ProgressMetric) -> MetricTrend? {
        guard points.count > 1, let first = points.first, let last = points.last else { return nil }
        return MetricTrend(current: last.value, previous: first.value) { format(metric, $0) }
    }

    private func format(_ metric: ProgressMetric, _ value: Double) -> String {
        metric == .oneRepMax ? GravityFormat.weight(value.rounded()) : GravityFormat.volume(value)
    }

    @ViewBuilder
    private var chart: some View {
        let metrics = ProgressMetric.allCases.filter { !series($0, in: history).isEmpty && ($0 == .volume || usesWeight) }
        let selected = metrics.first { $0.rawValue == metric } ?? metrics.first ?? .volume
        let split = range.split(series(selected, in: history))
        DetailHeader(
            value: series(selected, in: history).last.map { format(selected, $0.value) } ?? "–",
            caption: "\(selected.title) · zuletzt",
            rating: split.current.isEmpty ? nil : GravityFormat.dateRange(range.interval()),
            ratingColor: GravityColor.textSecondary,
            change: periodChange(split.current, metric: selected),
            changeCaption: String(localized: "im Zeitraum")
        )
        bestLine(metricItem(selected, history: history))
        DetailChart(
            points: split.current,
            comparison: split.previous,
            color: GravityColor.strength,
            domain: range.range == .all ? nil : range.interval(),
            bucket: range.range.bucket
        ) { format(selected, $0) }
        .frame(height: 220)
        if metrics.count > 1 {
            metricToggle(metrics, selected: selected)
        }
        TimeRangeBar(selection: $range)
        if selected == .oneRepMax {
            Text("1RM nach Epley aus Sätzen bis 12 Wiederholungen, umgerechnet auf die Referenz-Variante.")
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textTertiary)
        }
    }

    /// Bestwert im gewählten Zeitraum mit Vergleich zum Zeitraum davor.
    /// Bestwert und Trend direkt unter dem Wert (Variante 16A, 09.12.2026), statt Kennzahl-Kacheln.
    @ViewBuilder
    private func bestLine(_ item: MetricItem) -> some View {
        if item.value != "–" {
            HStack(spacing: GravitySpacing.small) {
                HStack(spacing: GravitySpacing.xxSmall) {
                    Text("Bestwert")
                        .foregroundStyle(GravityColor.textSecondary)
                    Text(item.value)
                        .foregroundStyle(GravityColor.textPrimary)
                }
                .font(.gravity(.subheadline, weight: .semibold))
                if let trend = item.trend, range.range != .all {
                    Text("\(trend.text) \(range.range.previousTitle)")
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(trend.color)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    /// Leiser Umschalter zwischen 1RM und Volumen unter dem Diagramm.
    private func metricToggle(_ metrics: [ProgressMetric], selected: ProgressMetric) -> some View {
        HStack(spacing: GravitySpacing.medium) {
            ForEach(metrics, id: \.self) { item in
                Button {
                    withAnimation(.snappy) { metric = item.rawValue }
                } label: {
                    Text(item.shortTitle)
                        .font(.gravity(.footnote, weight: .semibold))
                        .foregroundStyle(item == selected ? GravityColor.textPrimary : GravityColor.textTertiary)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == selected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
    }

    private func metricItem(_ metric: ProgressMetric, history: ExerciseHistory) -> MetricItem {
        let split = range.split(series(metric, in: history))
        let best = split.current.map(\.value).max()
        let previousBest = split.previous.map(\.value).max()
        let trend: MetricTrend? = if let best, let previousBest {
            MetricTrend(current: best, previous: previousBest)
        } else {
            nil
        }
        return MetricItem(
            id: metric.rawValue,
            title: metric.title,
            value: best.map { format(metric, $0) } ?? "–",
            trend: trend,
            note: best == nil ? String(localized: "Keine Einheit") : String(localized: "Bestwert")
        )
    }
}

/// Bestleistungen und letzte Einheiten einer Übung als Panels (AN-03).
struct ExerciseHistoryPanels: View {
    let history: ExerciseHistory

    var body: some View {
        if !history.sessions.isEmpty {
            let byGrip = history.recordsByGrip
            ForEach(Array(byGrip.enumerated()), id: \.offset) { _, item in
                // Mehrere Griffe: getrennte Bestleistungen mit Griff im Titel (CA-07).
                records(item.records, title: byGrip.count > 1 ? Grip.displayName(item.grip) : nil)
            }
            recent
        }
    }

    @ViewBuilder
    private func records(_ records: PersonalRecords, title: String?) -> some View {
        let items = recordItems(records)
        let heading = title.map { String(localized: "Bestleistungen · \($0)") } ?? String(localized: "Bestleistungen")
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                SectionHeader(heading)
                StatGrid(items, accent: GravityColor.highlight)
            }
        }
        let weights = records.mostRepsByWeight.keys.sorted(by: >).prefix(5).map { $0 }
        if !weights.isEmpty {
            GravityPanel(title.map { "\(PersonalRecordKind.mostReps.displayName) · \($0)" } ?? PersonalRecordKind.mostReps.displayName) {
                ForEach(weights, id: \.self) { weight in
                    PanelRow(GravityFormat.weight(weight), value: "\(records.mostRepsByWeight[weight] ?? 0) Wdh.")
                }
            }
        }
    }

    private func recordItems(_ records: PersonalRecords) -> [StatItem] {
        var items: [StatItem] = []
        if let hold = records.longestHold {
            items.append(StatItem(PersonalRecordKind.longestHold.displayName, value: GravityFormat.clock(hold)))
        }
        if let weight = records.heaviestWeight {
            items.append(StatItem(PersonalRecordKind.heaviestWeight.displayName, value: GravityFormat.weight(weight)))
        }
        if let oneRepMax = records.bestOneRepMax {
            items.append(StatItem(PersonalRecordKind.bestOneRepMax.displayName, value: GravityFormat.weight(oneRepMax.rounded())))
        }
        if let setVolume = records.bestSetVolume {
            items.append(StatItem(PersonalRecordKind.bestSetVolume.displayName, value: GravityFormat.volume(setVolume)))
        }
        if let sessionVolume = records.bestSessionVolume {
            items.append(StatItem(PersonalRecordKind.bestSessionVolume.displayName, value: GravityFormat.volume(sessionVolume)))
        }
        return items
    }

    private var recent: some View {
        GravityPanel("Letzte Einheiten") {
            ForEach(history.recentEntries()) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.workout.map { GravityFormat.day($0.startedAt) } ?? "")
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(summary(of: entry))
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
        }
    }

    /// Arbeitssätze kompakt, z. B. „80 kg × 8 · 80 kg × 7“ oder „+10 kg × 6 (Weit)“.
    private func summary(of entry: WorkoutExercise) -> String {
        entry.loggedSets
            .filter(\.countsTowardStatistics)
            .map { set in
                let values = SetValuesFormat.describe(set.values, kind: set.kind, includesRIR: false)
                let technique = SetTechniqueFormat.describe(set.technique)
                return technique.isEmpty ? values : "\(values) (\(technique))"
            }
            .joined(separator: " · ")
    }
}

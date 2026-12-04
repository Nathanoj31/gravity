import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import StrengthEngine
import SwiftUI

/// Verlauf, geschätztes 1RM, Bestleistungen und letzte Einheiten einer Übung (EX-09, AN-02, AN-03).
struct ExerciseProgressSection: View {
    let exercise: Exercise

    @State private var range = TimeRangeSelection(range: .quarter)
    @State private var metric = ProgressMetric.oneRepMax.rawValue

    var body: some View {
        let history = ExerciseHistory(exercise: exercise)
        if history.sessions.isEmpty {
            Section("Verlauf") {
                Text("Noch keine abgeschlossene Einheit mit dieser Übung.")
                    .foregroundStyle(GravityColor.textSecondary)
            }
        } else {
            chartSection(history)
            recordsSection(history.records)
            recentSection(history)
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
    }

    private func series(_ metric: ProgressMetric, in history: ExerciseHistory) -> [DetailChartPoint] {
        let values = metric == .oneRepMax ? history.oneRepMaxSeries : history.volumeSeries
        return values.map { DetailChartPoint(date: $0.date, value: $0.value) }
    }

    private func format(_ metric: ProgressMetric, _ value: Double) -> String {
        metric == .oneRepMax ? GravityFormat.weight(value.rounded()) : GravityFormat.volume(value)
    }

    /// Kopf, Kennzahl-Leiste, Diagramm und Zeitraum als ein zusammenhängender Block ohne Listen-Box.
    @ViewBuilder
    private func chartSection(_ history: ExerciseHistory) -> some View {
        let metrics = ProgressMetric.allCases.filter { !series($0, in: history).isEmpty && ($0 == .volume || usesWeight) }
        let selected = metrics.first { $0.rawValue == metric } ?? metrics.first ?? .volume
        let split = range.split(series(selected, in: history))
        Section {
            VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                DetailHeader(
                    value: series(selected, in: history).last.map { format(selected, $0.value) } ?? "–",
                    caption: "\(selected.title) · zuletzt",
                    rating: split.current.isEmpty ? nil : GravityFormat.dateRange(range.interval()),
                    ratingColor: GravityColor.textSecondary
                )
                if metrics.count > 1 {
                    MetricStrip(items: metrics.map { metricItem($0, history: history) }, selection: $metric)
                }
                DetailChart(
                    points: split.current,
                    comparison: split.previous,
                    color: GravityColor.strength,
                    domain: range.range == .all ? nil : range.interval(),
                    bucket: range.range.bucket
                ) { format(selected, $0) }
                .frame(height: 220)
                TimeRangeBar(selection: $range)
                if selected == .oneRepMax {
                    Text("1RM nach Epley aus Sätzen bis 12 Wiederholungen, umgerechnet auf die Referenz-Variante.")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .padding(.vertical, GravitySpacing.xSmall)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: GravitySpacing.medium, bottom: 0, trailing: GravitySpacing.medium))
        }
    }

    /// Bestwert im gewählten Zeitraum mit Vergleich zum Zeitraum davor.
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

    private func recordsSection(_ records: PersonalRecords) -> some View {
        Section("Bestleistungen") {
            let items = recordItems(records)
            if !items.isEmpty {
                StatGrid(items, accent: GravityColor.highlight)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            let weights = records.mostRepsByWeight.keys.sorted(by: >).prefix(5).map { $0 }
            if !weights.isEmpty {
                DisclosureGroup(PersonalRecordKind.mostReps.displayName) {
                    ForEach(weights, id: \.self) { weight in
                        LabeledContent(GravityFormat.weight(weight), value: "\(records.mostRepsByWeight[weight] ?? 0) Wdh.")
                    }
                }
            }
        }
    }

    private func recordItems(_ records: PersonalRecords) -> [StatItem] {
        var items: [StatItem] = []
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

    private func recentSection(_ history: ExerciseHistory) -> some View {
        Section("Letzte Einheiten") {
            ForEach(history.recentEntries()) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.workout.map { GravityFormat.day($0.startedAt) } ?? "")
                        .font(.subheadline.weight(.semibold))
                    Text(summary(of: entry))
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
        }
    }

    /// Arbeitssätze kompakt, z. B. „80 kg × 8 · 80 kg × 7“.
    private func summary(of entry: WorkoutExercise) -> String {
        entry.loggedSets
            .filter(\.countsTowardStatistics)
            .map { set in
                let reps = set.values.reps.map { " × \($0)" } ?? ""
                if let weight = set.values.weight { return GravityFormat.weight(weight) + reps }
                if let seconds = set.values.durationSeconds { return GravityFormat.clock(seconds) }
                return reps.isEmpty ? "–" : "\(set.values.reps ?? 0) Wdh."
            }
            .joined(separator: " · ")
    }
}

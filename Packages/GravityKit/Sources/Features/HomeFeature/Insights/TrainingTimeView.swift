import Analytics
import Charts
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Trainingszeit: Summe und Dauer je Zeitraum mit Vergleich zum Zeitraum davor,
/// Verteilung über Wochentage und Tageszeit (AN-07).
struct TrainingTimeView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var range = TimeRangeSelection(range: .month)
    @State private var metric = TimeMetric.total.rawValue

    private enum TimeMetric: String, CaseIterable {
        case total
        case count
        case average
    }

    var body: some View {
        SkeletonGate(.detail, title: "Trainingszeit") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let distribution = analytics.trainingTime
        let current = PeriodStats(analytics.digests(in: range.interval()))
        let previous = range.previousInterval().map { PeriodStats(analytics.digests(in: $0)) }
        let selected = TimeMetric(rawValue: metric) ?? .total
        let points = chartPoints(analytics.digests, metric: selected)
        DetailScreen("Trainingszeit") {
            DetailHeader(
                value: GravityFormat.duration(current.duration),
                caption: GravityFormat.dateRange(range.interval()),
                rating: WeeklyGoalText.sessionCount(current.workouts),
                ratingColor: GravityColor.cardio,
                change: previous.flatMap { MetricTrend(current: current.duration, previous: $0.duration) },
                changeCaption: String(localized: "zum Zeitraum davor")
            )
            MetricStrip(items: metricItems(current: current, previous: previous), selection: $metric)
            DetailChart(
                points: points,
                style: selected == .average ? .line : .bar,
                color: GravityColor.cardio,
                domain: range.range == .all ? nil : range.interval(),
                bucket: range.range.bucket
            ) { value in
                selected == .count ? GravityFormat.number(value, maxFractionDigits: 1) : GravityFormat.duration(value * 60)
            }
            .frame(height: 220)
            TimeRangeBar(selection: $range)
        } content: {
            GravityPanel("Wann du trainierst", footer: "Über alle Trainings.") {
                chartBlock("Wochentage") {
                    Chart(weekdays(distribution)) { item in
                        BarMark(x: .value("Tag", item.label), y: .value("Trainings", item.count))
                            .foregroundStyle(
                                item.count == weekdays(distribution).map(\.count).max()
                                    ? AnyShapeStyle(GravityColor.Data.strength)
                                    : AnyShapeStyle(GravityColor.Data.strength.opacity(0.45))
                            )
                            .cornerRadius(4)
                    }
                    .chartYAxis(.hidden)
                }
                chartBlock(distribution.favoriteHour.map { "Tageszeit · am liebsten um \($0) Uhr" } ?? "Tageszeit") {
                    Chart(hours(distribution)) { item in
                        BarMark(x: .value("Uhrzeit", item.hour), y: .value("Trainings", item.count))
                            .foregroundStyle(GravityColor.strength.gradient)
                            .cornerRadius(3)
                    }
                    .chartXScale(domain: 0...23)
                    .chartYAxis(.hidden)
                    .chartXAxis {
                        AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                            AxisValueLabel { Text("\(value.as(Int.self) ?? 0) Uhr") }
                        }
                    }
                }
            }
        }
    }

    /// Werte je Abschnitt des Zeitraums: Minuten gesamt, Anzahl oder Ø Minuten pro Training.
    private func chartPoints(_ digests: [WorkoutDigest], metric: TimeMetric) -> [DetailChartPoint] {
        let interval = range.interval()
        let shown = digests.filter { interval.contains($0.startedAt) }
        let minutes = DetailChartPoint.summed(
            shown.map { DetailChartPoint(date: $0.startedAt, value: $0.duration / 60) },
            by: range.range.bucket
        )
        let counts = DetailChartPoint.summed(shown.map { DetailChartPoint(date: $0.startedAt, value: 1) }, by: range.range.bucket)
        switch metric {
        case .total: return minutes
        case .count: return counts
        case .average:
            return zip(minutes, counts).map { DetailChartPoint(date: $0.date, value: $0.value / max($1.value, 1)) }
        }
    }

    private func metricItems(current: PeriodStats, previous: PeriodStats?) -> [MetricItem] {
        [
            MetricItem(
                id: TimeMetric.total.rawValue,
                title: String(localized: "Gesamtzeit"),
                value: GravityFormat.duration(current.duration),
                trend: previous.flatMap { MetricTrend(current: current.duration, previous: $0.duration) }
            ),
            MetricItem(
                id: TimeMetric.count.rawValue,
                title: String(localized: "Trainings"),
                value: "\(current.workouts)",
                trend: previous.flatMap { MetricTrend(current: Double(current.workouts), previous: Double($0.workouts)) }
            ),
            MetricItem(
                id: TimeMetric.average.rawValue,
                title: String(localized: "Ø Dauer"),
                value: current.workouts > 0 ? GravityFormat.duration(current.averageDuration) : "–",
                trend: previous.flatMap { previous in
                    current.workouts > 0 && previous.workouts > 0
                        ? MetricTrend(current: current.averageDuration, previous: previous.averageDuration, higherIsBetter: nil)
                        : nil
                }
            ),
        ]
    }

    private func chartBlock<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text(title)
                .font(GravityFont.metricLabel)
                .foregroundStyle(GravityColor.textSecondary)
            content().frame(height: 150)
        }
        .padding(.vertical, GravitySpacing.xxSmall)
    }

    /// Wochentage Montag bis Sonntag; `byWeekday` nutzt die Kalender-Nummern (1 = Sonntag).
    private func weekdays(_ distribution: TrainingTimeDistribution) -> [WeekdayCount] {
        let labels = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        let numbers = [2, 3, 4, 5, 6, 7, 1]
        return zip(labels, numbers).map { WeekdayCount(label: $0, count: distribution.byWeekday[$1] ?? 0) }
    }

    private func hours(_ distribution: TrainingTimeDistribution) -> [HourCount] {
        distribution.byHour.sorted { $0.key < $1.key }.map { HourCount(hour: $0.key, count: $0.value) }
    }
}

private struct WeekdayCount: Identifiable {
    let label: String
    let count: Int

    var id: String { label }
}

private struct HourCount: Identifiable {
    let hour: Int
    let count: Int

    var id: Int { hour }
}

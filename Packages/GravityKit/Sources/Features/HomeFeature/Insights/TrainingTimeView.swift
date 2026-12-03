import Analytics
import Charts
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Trainingszeit: Dauer je Training, Summe je Woche und Monat, Verteilung über Wochentage und Tageszeit (AN-07).
struct TrainingTimeView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]

    var body: some View {
        let analytics = WorkoutAnalytics(workouts: workouts)
        let distribution = analytics.trainingTime
        let month = PeriodStats(analytics.digests(in: analytics.month(containing: .now)))
        let week = PeriodStats(analytics.digests(in: analytics.week(containing: .now)))
        GravityScreen("Trainingszeit") {
            TileGrid {
                GravityTile(
                    title: "Diese Woche",
                    value: GravityFormat.duration(week.duration),
                    subtitle: "\(week.workouts) Trainings",
                    accent: GravityColor.cardio,
                    showsDisclosure: false
                )
                GravityTile(
                    title: "Dieser Monat",
                    value: GravityFormat.duration(month.duration),
                    subtitle: month.workouts > 0 ? "Ø \(GravityFormat.duration(month.averageDuration)) pro Training" : "Noch kein Training",
                    accent: GravityColor.cardio,
                    showsDisclosure: false
                )
            }

            chartCard("Dauer der letzten Trainings") {
                Chart(analytics.digests.suffix(20)) { digest in
                    BarMark(x: .value("Datum", digest.startedAt, unit: .day), y: .value("Minuten", digest.duration / 60))
                        .foregroundStyle(GravityColor.cardio)
                }
                .chartYAxisLabel("min")
            }

            chartCard("Wochentage") {
                Chart(weekdays(distribution)) { item in
                    BarMark(x: .value("Tag", item.label), y: .value("Trainings", item.count))
                        .foregroundStyle(GravityColor.accentDefault)
                }
            }

            chartCard(distribution.favoriteHour.map { "Tageszeit · am liebsten um \($0) Uhr" } ?? "Tageszeit") {
                Chart(hours(distribution)) { item in
                    BarMark(x: .value("Uhrzeit", item.hour), y: .value("Trainings", item.count))
                        .foregroundStyle(GravityColor.strength)
                }
                .chartXScale(domain: 0...23)
                .chartXAxis {
                    AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                        AxisGridLine()
                        AxisValueLabel { Text("\(value.as(Int.self) ?? 0) Uhr") }
                    }
                }
            }
        }
    }

    private func chartCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text(title).font(.headline)
            content().frame(height: 180)
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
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

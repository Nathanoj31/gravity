import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

/// Kennzahlen des gewählten Zeitraums in vier Spalten, darunter ein kleiner Pfeil mit der Veränderung zum Vorzeitraum.
struct CalendarSummary: View {
    let scope: CalendarScope
    let current: [WorkoutDigest]
    let previous: [WorkoutDigest]

    var body: some View {
        let comparison = Comparison(current: current, previous: previous)
        HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
            metric(
                title: "Tage",
                value: "\(comparison.current.trainingDays)",
                trend: trend(Double(comparison.current.trainingDays), Double(comparison.previous.trainingDays)) { "\(Int($0))" }
            )
            metric(
                title: "Zeit",
                value: GravityFormat.duration(comparison.current.duration),
                trend: trend(comparison.current.duration, comparison.previous.duration)
            )
            metric(
                title: "Volumen",
                value: GravityFormat.volume(comparison.current.volume),
                trend: trend(comparison.current.volume, comparison.previous.volume)
            )
            metric(
                title: "Sätze",
                value: "\(comparison.current.workingSets)",
                trend: trend(Double(comparison.current.workingSets), Double(comparison.previous.workingSets)) { "\(Int($0))" }
            )
        }
        .padding(.horizontal, GravitySpacing.medium)
        .padding(.vertical, GravitySpacing.small)
    }

    private var previousLabel: String {
        switch scope {
        case .week: "Vorwoche"
        case .month: "Vormonat"
        case .year: "Vorjahr"
        }
    }

    /// Veränderung zum Vorzeitraum; ohne Trainings in beiden Zeiträumen gibt es nichts zu vergleichen.
    private func trend(_ current: Double, _ previous: Double, formatDifference: ((Double) -> String)? = nil) -> MetricTrend? {
        guard current > 0 || previous > 0 else { return nil }
        return MetricTrend(current: current, previous: previous, formatDifference: formatDifference)
    }

    private func metric(title: String, value: String, trend: MetricTrend?) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(title)
                .font(GravityFont.metricLabel)
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.gravity(.headline, weight: .bold, design: .rounded))
                .foregroundStyle(GravityColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let trend {
                CompactTrend(trend: trend)
            } else {
                Text("– \(previousLabel)")
                    .font(.gravity(.caption2))
                    .foregroundStyle(GravityColor.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Kleiner Dreieck-Pfeil mit der Veränderung, z. B. „▲ 2“ in Grün; ruhiger als ein `TrendBadge`.
private struct CompactTrend: View {
    let trend: MetricTrend

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.gravity(size: 8, weight: .bold))
            Text(trend.text.trimmingCharacters(in: CharacterSet(charactersIn: "+−±")))
                .monospacedDigit()
        }
        .font(.gravity(.caption, weight: .semibold))
        .foregroundStyle(trend.color)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var icon: String {
        switch trend.direction {
        case .increase: "arrowtriangle.up.fill"
        case .decrease: "arrowtriangle.down.fill"
        case .unchanged: "equal"
        }
    }
}

/// Trainings eines Tages oder einer Woche unter dem Kalender; Tippen öffnet die Detailansicht.
struct CalendarDayList: View {
    let title: String
    let workouts: [Workout]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(title)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textSecondary)
            if workouts.isEmpty {
                Text("Kein Gym-Training")
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.vertical, GravitySpacing.xxSmall)
            } else {
                ForEach(workouts) { workout in
                    NavigationLink(value: HistoryRoute.workout(workout.id)) {
                        CalendarWorkoutRow(workout: workout)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Kompakte Zeile mit Farbmarke (Kraft, Cardio oder Zuhause), Titel und Kennzahlen wie in der Liste darunter.
private struct CalendarWorkoutRow: View {
    let workout: Workout

    static func color(of workout: Workout) -> Color {
        if workout.trainingKind != .gym { return GravityColor.Data.home }
        return workout.isCardioSession ? GravityColor.Data.cardio : GravityColor.Data.strength
    }

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Self.color(of: workout))
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: GravitySpacing.xSmall) {
                    Text(workout.displayTitle)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                    if workout.isShortSession {
                        WorkoutTag(title: String(localized: "kurz"))
                    }
                }
                Text(WorkoutRowText.details(for: workout))
                    .font(.gravity(.caption))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.gravity(.footnote, weight: .semibold))
                .foregroundStyle(GravityColor.textTertiary)
        }
        .contentShape(.rect)
    }
}

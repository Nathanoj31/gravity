import DesignSystem
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

/// Kennzahlen des gewählten Zeitraums nebeneinander, jeweils mit Veränderung zum Vorzeitraum.
struct CalendarSummary: View {
    let scope: CalendarScope
    let current: [WorkoutDigest]
    let previous: [WorkoutDigest]

    var body: some View {
        let comparison = Comparison(current: current, previous: previous)
        HStack(spacing: 0) {
            metric(
                title: "Trainingstage",
                value: "\(comparison.current.trainingDays)",
                trend: trend(Double(comparison.current.trainingDays), Double(comparison.previous.trainingDays)) { "\(Int($0))" }
            )
            separator
            metric(
                title: "Zeit",
                value: GravityFormat.duration(comparison.current.duration),
                trend: trend(comparison.current.duration, comparison.previous.duration)
            )
            separator
            metric(
                title: "Volumen",
                value: GravityFormat.volume(comparison.current.volume),
                trend: trend(comparison.current.volume, comparison.previous.volume)
            )
        }
        .padding(.vertical, GravitySpacing.small)
    }

    private var separator: some View {
        Rectangle()
            .fill(GravityColor.hairline)
            .frame(width: 1, height: 52)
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
        VStack(spacing: GravitySpacing.xxSmall) {
            Text(title)
                .font(GravityFont.metricLabel)
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(GravityColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let trend {
                TrendBadge(trend)
                    .font(.caption.weight(.semibold))
            } else {
                Text("– \(previousLabel)")
                    .font(.caption2)
                    .foregroundStyle(GravityColor.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, GravitySpacing.xxSmall)
        .accessibilityElement(children: .combine)
    }
}

/// Trainings eines Tages oder einer Woche unter dem Kalender; Tippen öffnet die Detailansicht.
struct CalendarDayList: View {
    let title: String
    let workouts: [Workout]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GravityColor.textSecondary)
            if workouts.isEmpty {
                Text("Kein Gym-Training")
                    .font(.subheadline)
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

/// Kompakte Zeile mit Farbmarke (Kraft oder Cardio), Titel und Kennzahlen wie in der Liste darunter.
private struct CalendarWorkoutRow: View {
    let workout: Workout

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(workout.isCardioSession ? GravityColor.Data.cardio : GravityColor.Data.strength)
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: GravitySpacing.xSmall) {
                    Text(workout.displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                    if workout.isShortSession {
                        WorkoutTag(title: String(localized: "kurz"))
                    }
                }
                Text(WorkoutRowText.details(for: workout))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GravityColor.textTertiary)
        }
        .contentShape(.rect)
    }
}

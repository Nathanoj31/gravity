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
                title: "Trainings",
                value: "\(comparison.current.workouts)",
                change: difference(comparison.workoutDifference)
            )
            separator
            metric(
                title: "Zeit",
                value: GravityFormat.duration(comparison.current.duration),
                change: percent(comparison.durationChange)
            )
            separator
            metric(
                title: "Volumen",
                value: GravityFormat.volume(comparison.current.volume),
                change: percent(comparison.volumeChange)
            )
        }
        .padding(.vertical, GravitySpacing.small)
    }

    private var separator: some View {
        Rectangle()
            .fill(GravityColor.textPrimary.opacity(0.08))
            .frame(width: 1, height: 44)
    }

    private var previousLabel: String {
        switch scope {
        case .week: "Vorwoche"
        case .month: "Vormonat"
        case .year: "Vorjahr"
        }
    }

    private func metric(title: String, value: String, change: (text: String, isUp: Bool)?) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(GravityColor.textSecondary)
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(GravityColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let change {
                Label(change.text, systemImage: change.isUp ? "arrow.up" : "arrow.down")
                    .labelStyle(.titleAndIcon)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(change.isUp ? GravityColor.recovery : GravityColor.strength)
                    .lineLimit(1)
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

    private func difference(_ value: Int) -> (text: String, isUp: Bool)? {
        guard value != 0 else { return nil }
        return ("\(abs(value))", value > 0)
    }

    private func percent(_ change: Double?) -> (text: String, isUp: Bool)? {
        guard let change, change.isFinite, abs(change) >= 0.005 else { return nil }
        let rounded = Int((abs(change) * 100).rounded())
        return ("\(rounded) %", change > 0)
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

/// Kompakte Zeile mit Farbmarke, Titel, Uhrzeit und Dauer.
private struct CalendarWorkoutRow: View {
    let workout: Workout

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(GravityColor.accent)
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                Text("\(GravityFormat.time(workout.startedAt)) · \(GravityFormat.duration(workout.duration()))")
                    .font(.caption)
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

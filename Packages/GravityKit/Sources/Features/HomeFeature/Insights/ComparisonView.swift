import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Zeiträume für den Vergleich (AN-09).
enum ComparisonPeriod: String, CaseIterable, Identifiable {
    case week
    case month
    case thirtyDays

    var id: Self { self }

    var title: String {
        switch self {
        case .week: "Woche"
        case .month: "Monat"
        case .thirtyDays: "30 Tage"
        }
    }

    var labels: (current: String, previous: String) {
        switch self {
        case .week: ("Diese Woche", "Vorwoche")
        case .month: ("Dieser Monat", "Vormonat")
        case .thirtyDays: ("Letzte 30 Tage", "30 Tage davor")
        }
    }

    @MainActor
    func intervals(in analytics: WorkoutAnalytics, now: Date) -> (current: DateInterval, previous: DateInterval) {
        switch self {
        case .week:
            let current = analytics.week(containing: now)
            return (current, analytics.week(containing: current.start.addingTimeInterval(-86_400)))
        case .month:
            let current = analytics.month(containing: now)
            return (current, analytics.month(containing: current.start.addingTimeInterval(-86_400)))
        case .thirtyDays:
            let current = DateInterval(start: now.addingTimeInterval(-30 * 86_400), end: now)
            return (current, DateInterval(start: current.start.addingTimeInterval(-30 * 86_400), end: current.start))
        }
    }

    @MainActor
    func comparison(in analytics: WorkoutAnalytics, now: Date) -> Comparison {
        let intervals = intervals(in: analytics, now: now)
        return Comparison(current: analytics.digests(in: intervals.current), previous: analytics.digests(in: intervals.previous))
    }
}

/// Zwei Zeiträume nebeneinander: Trainings, Dauer, Volumen, Sätze, Bestleistungen (AN-09).
struct ComparisonView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var period: ComparisonPeriod = .week

    var body: some View {
        SkeletonGate(.detail, title: "Vergleich") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let comparison = period.comparison(in: analytics, now: .now)
        DetailScreen("Vergleich") {
            Picker("Zeitraum", selection: $period) {
                ForEach(ComparisonPeriod.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            VStack(spacing: 0) {
                header
                row(
                    "Trainingstage",
                    current: "\(comparison.current.trainingDays)",
                    previous: "\(comparison.previous.trainingDays)",
                    change: nil
                )
                row("Trainings", current: "\(comparison.current.workouts)", previous: "\(comparison.previous.workouts)", change: nil)
                row(
                    "Dauer",
                    current: GravityFormat.duration(comparison.current.duration),
                    previous: GravityFormat.duration(comparison.previous.duration),
                    change: comparison.durationChange
                )
                row(
                    "Volumen",
                    current: GravityFormat.volume(comparison.current.volume),
                    previous: GravityFormat.volume(comparison.previous.volume),
                    change: comparison.volumeChange
                )
                row(
                    "Arbeitssätze",
                    current: "\(comparison.current.workingSets)",
                    previous: "\(comparison.previous.workingSets)",
                    change: comparison.setsChange
                )
                row(
                    "Bestleistungen",
                    current: "\(comparison.current.personalRecords)",
                    previous: "\(comparison.previous.personalRecords)",
                    change: nil
                )
            }
            .padding(.horizontal, GravitySpacing.medium)
            .panelSurface()

            if comparison.previous.workouts == 0 {
                Label(
                    String(localized: "„\(period.labels.previous)“ hat noch keine Trainings. ")
                        + String(localized: "Veränderungen in Prozent erscheinen, sobald beide Zeiträume Daten haben."),
                    systemImage: "info.circle"
                )
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
            }

            MuscleSetsComparison(current: comparison.current.setsPerMuscle, previous: comparison.previous.setsPerMuscle)
        }
    }

    private var header: some View {
        HStack {
            Text("").frame(maxWidth: .infinity, alignment: .leading)
            Text(period.labels.current).frame(maxWidth: .infinity, alignment: .trailing)
            Text(period.labels.previous).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.gravity(.caption, weight: .semibold))
        .foregroundStyle(GravityColor.textSecondary)
        .padding(.vertical, GravitySpacing.small)
    }

    private func row(_ title: String, current: String, previous: String, change: Double?) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(GravityColor.muted)
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(current).monospacedDigit()
                    if let change {
                        Text(DashboardFormat.percentChange(change))
                            .font(.gravity(.caption))
                            .foregroundStyle(DashboardFormat.changeColor(change))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                Text(previous)
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.gravity(.subheadline))
            .padding(.vertical, GravitySpacing.small)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Sätze je Muskel in zwei Zeiträumen als doppelte Balken.
struct MuscleSetsComparison: View {
    let current: [MuscleGroup: Double]
    let previous: [MuscleGroup: Double]

    var body: some View {
        let muscles = MuscleGroup.allCases.filter { (current[$0] ?? 0) + (previous[$0] ?? 0) > 0 }
        let maximum = max(muscles.map { max(current[$0] ?? 0, previous[$0] ?? 0) }.max() ?? 1, 1)
        if !muscles.isEmpty {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                SectionHeader("Sätze pro Muskel")
                VStack(spacing: GravitySpacing.small) {
                    ForEach(muscles, id: \.self) { muscle in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(muscle.displayName).font(.gravity(.caption, weight: .semibold))
                                Spacer()
                                Text(
                                    "\(GravityFormat.number(current[muscle] ?? 0, maxFractionDigits: 1)) / "
                                        + GravityFormat.number(previous[muscle] ?? 0, maxFractionDigits: 1)
                                )
                                .font(.gravity(.caption))
                                .monospacedDigit()
                                .foregroundStyle(GravityColor.textSecondary)
                            }
                            MiniProgressBar(fraction: (current[muscle] ?? 0) / maximum, color: GravityColor.strength)
                            MiniProgressBar(fraction: (previous[muscle] ?? 0) / maximum, color: GravityColor.muted)
                        }
                    }
                }
                .padding(GravitySpacing.medium)
                .panelSurface()
            }
        }
    }
}

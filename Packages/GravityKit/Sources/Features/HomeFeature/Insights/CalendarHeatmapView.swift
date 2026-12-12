import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Kalender-Heatmap der Trainingstage mit aktuellem und längstem Streak (AN-05).
struct CalendarHeatmapView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(PlannedRestDays.storageKey) private var restDaysStorage = ""
    @AppStorage(WeeklyGoalPlan.storageKey) private var goalStorage = ""
    @AppStorage(GtGSettings.storageKey) private var gtgSettings: Data?

    /// So viele Monate zeigt die Ansicht, neuester zuerst.
    private let monthCount = 6

    var body: some View {
        SkeletonGate(.list, title: "Kalender") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let context = WeeklyGoalContext(
            planStorage: goalStorage,
            restDaysStorage: restDaysStorage,
            gtgSettings: gtgSettings,
            legacyGymTarget: weeklyTarget
        )
        let streak = analytics.streaks(context, now: .now)
        let goal = analytics.weeklyGoal(context, now: .now)
        let heatmap = analytics.heatmap
        let homeDays = analytics.activityLog(context).homeDays
        GravityScreen("Kalender") {
            TileGrid {
                GravityTile(
                    title: "Aktueller Streak",
                    value: streak.current == 1 ? "1 Woche" : "\(streak.current) Wochen",
                    subtitle: "\(goal.unitsDone) von \(GravityFormat.count(goal.unitsTarget, "Einheit", "Einheiten")) diese Woche",
                    accent: GravityColor.warning,
                    showsDisclosure: false
                )
                GravityTile(
                    title: "Längster Streak",
                    value: streak.longest == 1 ? "1 Woche" : "\(streak.longest) Wochen",
                    subtitle: "\(WeeklyGoalText.dayCount(analytics.trainingDays.count)) gesamt",
                    accent: GravityColor.warning,
                    showsDisclosure: false
                )
            }

            GravityPanel {
                PanelLinkRow(
                    title: String(localized: "Wochenziel"),
                    subtitle: context.plan.summary,
                    systemImage: "target",
                    tint: GravityColor.Data.strength
                ) {
                    WeeklyGoalEditorScreen()
                }
            }

            ForEach(months(calendar: analytics.calendar), id: \.self) { month in
                MonthHeatmap(month: month, counts: heatmap, homeDays: homeDays, calendar: analytics.calendar)
            }
        }
    }

    private func months(calendar: Calendar) -> [Date] {
        let current = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        return (0..<monthCount).compactMap { calendar.date(byAdding: .month, value: -$0, to: current) }
    }
}

/// Ein Monat als Raster mit Montag als erstem Tag: Gym-Tage gefüllt in der Kraft-Farbe,
/// Tage nur mit Zuhause-Einheit als violetter Ring (Jonathans Wahl 5C).
private struct MonthHeatmap: View {
    let month: Date
    let counts: [Date: Int]
    let homeDays: Set<Date>
    let calendar: Calendar

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(GravityFormat.month(month))
                .font(.gravity(.headline))
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.gravity(.caption2))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    cell(for: day)
                }
            }
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(GravityFormat.month(month)): \(GravityFormat.count(trainingDays, "Trainingstag", "Trainingstage"))")
    }

    private var weekdaySymbols: [String] {
        ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
    }

    /// Tage des Monats, vorne mit `nil` bis zum richtigen Wochentag aufgefüllt.
    private var cells: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let days = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: interval.start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let dates = days.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: interval.start) }
        return Array(repeating: nil, count: leading) + dates
    }

    private var trainingDays: Int {
        cells.compactMap { $0 }.filter { (counts[calendar.startOfDay(for: $0)] ?? 0) > 0 }.count
    }

    @ViewBuilder
    private func cell(for day: Date?) -> some View {
        if let day {
            let count = counts[calendar.startOfDay(for: day)] ?? 0
            let isHomeOnly = count == 0 && homeDays.contains(calendar.startOfDay(for: day))
            let isToday = calendar.isDateInToday(day)
            Text("\(calendar.component(.day, from: day))")
                .font(.gravity(.caption, weight: count > 0 ? .bold : .regular))
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 30)
                .foregroundStyle(count > 0 ? GravityColor.textPrimary : GravityColor.textSecondary)
                .background(
                    count > 0 ? GravityColor.Data.strength.opacity(count > 1 ? 1 : 0.75) : GravityColor.surfaceElevated,
                    in: .rect(cornerRadius: 8, style: .continuous)
                )
                .overlay {
                    if isHomeOnly {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(GravityColor.Data.home, lineWidth: 2)
                    }
                }
                .overlay {
                    if isToday {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(GravityColor.textPrimary, lineWidth: 1)
                    }
                }
        } else {
            Color.clear.frame(minHeight: 30)
        }
    }
}

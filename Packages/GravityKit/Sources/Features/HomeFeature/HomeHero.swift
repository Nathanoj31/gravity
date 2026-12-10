import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import SwiftUI

/// Kopfbereich des Home-Tabs: Trainingstage gegen das Wochenziel, Serie als Kapsel und Mo–So als Balken.
///
/// Zahl, Wochenleiste und Kachel „Trainingstage“ lesen alle `WorkoutAnalytics.weeklyGoal`.
struct HomeWeekHeader: View {
    let data: DashboardData

    var body: some View {
        let streak = data.streaks.current
        let progress = data.weeklyGoal
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(caption(progress))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "\(progress.days) / \(progress.target)")
                            .font(.system(size: 34, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(WeeklyGoalText.days(progress.days))
                            .font(.headline)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
                Spacer(minLength: GravitySpacing.xSmall)
                badge(streak: streak, progress: progress)
            }
            .accessibilityElement(children: .combine)
            WeekBars(days: weekDays)
                .padding(.top, GravitySpacing.xxSmall)
        }
    }

    /// „Diese Woche · KW 50“, bei übertroffenem Ziel z. B. „KW 50 · 1 Tag über dem Ziel“.
    private func caption(_ progress: WeeklyGoalProgress) -> String {
        let week = data.analytics.calendar.component(.weekOfYear, from: data.now)
        if progress.surplus > 0 {
            return String(localized: "KW \(week) · \(WeeklyGoalText.status(progress))")
        }
        return String(localized: "Diese Woche · KW \(week)")
    }

    /// Serie als Flammen-Kapsel; ohne Serie, aber mit erreichtem Ziel ein grüner Haken.
    @ViewBuilder
    private func badge(streak: Int, progress: WeeklyGoalProgress) -> some View {
        if streak > 0 {
            Label(String(localized: "\(streak) Wo."), systemImage: "flame.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .labelStyle(FlameLabelStyle())
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(GravityColor.surface, in: .capsule)
                .accessibilityLabel(String(localized: "\(streak) Wochen Serie"))
        } else if progress.isReached {
            StatusChip(title: String(localized: "Ziel erreicht"), systemImage: "checkmark", isActive: true)
        }
    }

    /// Montag bis Sonntag der laufenden Woche, trainierte Tage markiert.
    private var weekDays: [WeekDots.Day] {
        let calendar = data.analytics.calendar
        let week = data.thisWeek
        let trained = Set(
            data.analytics.digests
                .filter { week.contains($0.startedAt) }
                .map { calendar.startOfDay(for: $0.startedAt) }
        )
        let labels = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        return labels.enumerated().map { index, label in
            let day = calendar.date(byAdding: .day, value: index, to: week.start) ?? week.start
            return WeekDots.Day(
                label: label,
                isDone: trained.contains(calendar.startOfDay(for: day)),
                isToday: calendar.isDate(day, inSameDayAs: data.now),
                isRestDay: data.restDays.contains(day, calendar: calendar)
            )
        }
    }
}

/// Flamme in Bernstein (Serie wie im Widget), Text weiß.
private struct FlameLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon
                .foregroundStyle(GravityColor.Status.warning)
            configuration.title
        }
    }
}

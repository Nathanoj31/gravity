import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import SwiftUI

/// Kopfbereich des Home-Tabs: Trainingstage gegen das Wochenziel groß, Wochenleiste Mo–So und Serie.
///
/// Zahl, Wochenleiste und Kachel „Trainingstage“ lesen alle `WorkoutAnalytics.weeklyGoal`.
struct HomeWeekHeader: View {
    let data: DashboardData

    var body: some View {
        let streaks = data.streaks
        let progress = data.weeklyGoal
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            DetailHeader(
                value: "\(progress.days)",
                unit: WeeklyGoalText.unit(progress),
                caption: caption(progress),
                rating: rating(streak: streaks.current, progress: progress),
                ratingColor: progress.isReached ? GravityColor.Status.success : GravityColor.highlight
            )
            WeekDots(days: weekDays)
        }
    }

    /// „Diese Woche · KW 49“, bei übertroffenem Ziel z. B. „KW 49 · 1 Tag über dem Ziel“.
    private func caption(_ progress: WeeklyGoalProgress) -> String {
        let week = data.analytics.calendar.component(.weekOfYear, from: data.now)
        if progress.surplus > 0 {
            return String(localized: "KW \(week) · \(WeeklyGoalText.status(progress))")
        }
        return String(localized: "Diese Woche · KW \(week)")
    }

    private func rating(streak: Int, progress: WeeklyGoalProgress) -> String? {
        if streak > 0 { return String(localized: "\(streak) Wo. Serie") }
        return progress.isReached ? String(localized: "Ziel erreicht") : nil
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

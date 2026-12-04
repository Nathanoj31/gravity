import Analytics
import DesignSystem
import Foundation
import InsightsEngine
import SwiftUI

/// Kopfbereich des Home-Tabs: Wochenziel groß, Wochenleiste Mo–So und Serie.
struct HomeWeekHeader: View {
    let data: DashboardData

    var body: some View {
        let streaks = data.analytics.streaks(weeklyTarget: data.weeklyTarget, now: data.now)
        let done = streaks.thisWeek
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            DetailHeader(
                value: "\(done)",
                unit: String(localized: "von \(data.weeklyTarget) Trainings"),
                caption: String(localized: "Diese Woche · KW \(data.analytics.calendar.component(.weekOfYear, from: data.now))"),
                rating: rating(streak: streaks.current, done: done),
                ratingColor: done >= data.weeklyTarget ? GravityColor.positive : GravityColor.highlight
            )
            WeekDots(days: weekDays)
        }
    }

    private func rating(streak: Int, done: Int) -> String? {
        if streak > 0 { return String(localized: "\(streak) Wo. Serie") }
        return done >= data.weeklyTarget ? String(localized: "Ziel erreicht") : nil
    }

    /// Montag bis Sonntag der laufenden Woche, trainierte Tage markiert.
    private var weekDays: [WeekDots.Day] {
        let calendar = data.analytics.calendar
        let week = data.thisWeek
        let trained = Set(
            data.analytics.gymDigests
                .filter { week.contains($0.startedAt) }
                .map { calendar.startOfDay(for: $0.startedAt) }
        )
        let labels = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        return labels.enumerated().map { index, label in
            let day = calendar.date(byAdding: .day, value: index, to: week.start) ?? week.start
            return WeekDots.Day(
                label: label,
                isDone: trained.contains(calendar.startOfDay(for: day)),
                isToday: calendar.isDate(day, inSameDayAs: data.now)
            )
        }
    }
}

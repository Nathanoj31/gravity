import Analytics
import DesignSystem
import Foundation
import NotificationService
import SwiftUI

/// Karte auf Home, sonntags und montags: „Deine Woche als Story“.
struct WeekStoryTeaser: View {
    let review: WeekInReview
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Button(action: onOpen) {
                HStack(spacing: GravitySpacing.small) {
                    icon
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Deine Woche als Story")
                            .font(.headline)
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(WeekStoryReminder.summary(review))
                            .font(.footnote)
                            .foregroundStyle(GravityColor.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Öffnet den Wochen-Rückblick")
            Button("Ausblenden", systemImage: "xmark", action: onDismiss)
                .labelStyle(.iconOnly)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GravityColor.textTertiary)
                .frame(width: 32, height: 32)
                .contentShape(.rect)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
    }

    /// Kleines Story-Plakat: dieselben Farben wie die Seiten der Story.
    private var icon: some View {
        ZStack {
            LinearGradient(
                colors: [StoryTheme.violet.background, StoryTheme.red.background],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "play.fill")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 44, height: 44)
        .clipShape(.rect(cornerRadius: GravityRadius.icon, style: .continuous))
    }
}

/// Wann die Home-Karte erscheint und was die Sonntags-Mitteilung sagt.
@MainActor
enum WeekStoryReminder {
    /// Die Karte steht sonntags und montags auf Home, solange die Story dieser Woche nicht angesehen
    /// oder ausgeblendet wurde und es in der Woche Trainings gibt.
    static func teaserReview(
        _ analytics: WorkoutAnalytics,
        weeklyTarget: Int,
        lastSeenWeek: Double,
        now: Date
    ) -> WeekInReview? {
        let weekday = analytics.calendar.component(.weekday, from: now)
        // Calendar: 1 = Sonntag, 2 = Montag.
        guard weekday == 1 || weekday == 2 else { return nil }
        let week = analytics.storyWeek(now: now)
        guard week.start.timeIntervalSince1970 != lastSeenWeek else { return nil }
        return analytics.weekInReview(containing: week.start, weeklyTarget: weeklyTarget)
    }

    /// Plant die Mitteilung für Sonntag 19 Uhr dieser Woche mit den aktuellen Zahlen.
    /// Ohne Training in der Woche, nach 19 Uhr am Sonntag oder ausgeschaltet: keine Mitteilung.
    static func update(
        _ notifications: any NotificationScheduling,
        analytics: WorkoutAnalytics,
        weeklyTarget: Int,
        isEnabled: Bool,
        now: Date = .now
    ) {
        let calendar = analytics.calendar
        let week = analytics.week(containing: now)
        guard isEnabled,
              let sunday = calendar.date(byAdding: .day, value: 6, to: week.start),
              let fireDate = calendar.date(bySettingHour: WeekStorySettings.reminderHour, minute: 0, second: 0, of: sunday),
              fireDate > now,
              let review = analytics.weekInReview(containing: now, weeklyTarget: weeklyTarget)
        else {
            notifications.cancelWeekStory()
            return
        }
        notifications.scheduleWeekStory(
            at: fireDate,
            title: String(localized: "Deine Woche als Story"),
            body: summary(review) + String(localized: " Tippe für deinen Rückblick.")
        )
    }

    /// „KW 49 · 3 Trainingstage · 2 Bestleistungen“
    static func summary(_ review: WeekInReview) -> String {
        var parts = [
            WeekStoryText.weekTitle(review),
            GravityFormat.count(review.stats.trainingDays, "Trainingstag", "Trainingstage"),
        ]
        if review.stats.personalRecords > 0 {
            parts.append(GravityFormat.count(review.stats.personalRecords, "Bestleistung", "Bestleistungen"))
        } else if let muscle = review.topMuscles.first {
            parts.append(muscle.muscle.displayName)
        }
        return parts.joined(separator: " · ")
    }
}

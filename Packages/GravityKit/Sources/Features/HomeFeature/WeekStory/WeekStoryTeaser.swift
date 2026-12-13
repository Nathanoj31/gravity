import Analytics
import DesignSystem
import Foundation
import NotificationService
import SwiftUI

/// Karte auf Home, sonntags und montags: „Deine Woche als Story“ als kleines Story-Plakat
/// in den Farben der Story (Jonathans Wahl „Große Story-Karte“).
struct WeekStoryTeaser: View {
    let review: WeekInReview
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                Text(WeekStoryText.weekTitle(review))
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Text("Deine Woche als Story")
                    .font(.gravity(.title2, weight: .bold))
                    .foregroundStyle(.white)
                Text(WeekStoryReminder.details(review))
                    .font(.gravity(.subheadline))
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.leading)
                Label("Ansehen", systemImage: "play.fill")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.background)
                    .padding(.horizontal, GravitySpacing.medium)
                    .frame(height: 40)
                    .background(.white, in: .capsule)
                    .padding(.top, GravitySpacing.small)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(poster)
            .clipShape(.rect(cornerRadius: GravityRadius.tile, style: .continuous))
            .contentShape(.rect(cornerRadius: GravityRadius.tile, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Öffnet den Wochen-Rückblick")
        .overlay(alignment: .topTrailing) {
            Button("Ausblenden", systemImage: "xmark", action: onDismiss)
                .labelStyle(.iconOnly)
                .font(.gravity(.footnote, weight: .bold))
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
    }

    /// Verlauf aus denselben Farben wie die Seiten der Story.
    private var poster: some View {
        LinearGradient(
            colors: [StoryTheme.violet.background, StoryTheme.red.background],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            // Gedämpft, damit die Karte neben den ruhigen Kacheln nicht schreit.
            Color.black.opacity(0.18)
        }
    }
}

/// Wann die Home-Karte erscheint und was die Sonntags-Mitteilung sagt.
@MainActor
enum WeekStoryReminder {
    /// Die Karte steht sonntags und montags auf Home, bis sie über ihr × ausgeblendet wird
    /// (Ansehen blendet sie nicht aus, die Story lässt sich wiederholen), und es in der Woche Trainings gibt.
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
        "\(WeekStoryText.weekTitle(review)) · \(details(review))"
    }

    /// „3 Trainingstage · 2 Bestleistungen“ (ohne Kalenderwoche).
    static func details(_ review: WeekInReview) -> String {
        var parts = [GravityFormat.count(review.stats.trainingDays, "Trainingstag", "Trainingstage")]
        if review.stats.personalRecords > 0 {
            parts.append(GravityFormat.count(review.stats.personalRecords, "Bestleistung", "Bestleistungen"))
        } else if let muscle = review.topMuscles.first {
            parts.append(muscle.muscle.displayName)
        }
        return parts.joined(separator: " · ")
    }
}

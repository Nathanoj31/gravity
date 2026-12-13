import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import SwiftUI

/// Kopfbereich des Home-Tabs: Einheiten gegen das zusammengesetzte Wochenziel, Serie als Kapsel und
/// je Baustein (Gym, Samstag, Handstand, GtG) eine Zeile mit Segment-Balken (Jonathans Wahl 1B, 10.12.2026).
///
/// Zahl, Zeilen und Serie lesen `DashboardData.goal` und `DashboardData.streaks`; Tippen öffnet das Wochenziel.
struct HomeWeekHeader: View {
    let data: DashboardData

    var body: some View {
        let goal = data.goal
        let streak = data.streaks.current
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(caption(goal))
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "\(goal.unitsDone) / \(goal.unitsTarget)")
                            .font(.gravity(size: 34, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(unit(goal))
                            .font(.gravity(.headline))
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
                Spacer(minLength: GravitySpacing.xSmall)
                badge(streak: streak, goal: goal)
            }
            .accessibilityElement(children: .combine)
            VStack(spacing: 11) {
                ForEach(goal.parts) { part in
                    GoalPartRow(part: part)
                }
            }
            .padding(.top, GravitySpacing.xxSmall)
        }
        .contentShape(.rect)
    }

    /// „Diese Woche · KW 50“; mit Hinweis, wenn nur noch Zuhause-Einheiten für die Serie fehlen.
    private func caption(_ goal: CompositeGoalProgress) -> String {
        let week = data.analytics.calendar.component(.weekOfYear, from: data.now)
        if goal.isRestWeek { return String(localized: "KW \(week) · Ruhewoche") }
        if goal.isGymReached, !goal.isReached, goal.homeMissingForStreak > 0 {
            let missing = goal.homeMissingForStreak
            return missing == 1
                ? String(localized: "KW \(week) · Noch 1 Einheit zuhause")
                : String(localized: "KW \(week) · Noch \(missing) Einheiten zuhause")
        }
        return String(localized: "Diese Woche · KW \(week)")
    }

    /// Nur Gym im Ziel: wie bisher „Trainingstage“, sonst „Einheiten“.
    private func unit(_ goal: CompositeGoalProgress) -> String {
        if goal.homeParts.isEmpty { return WeeklyGoalText.days(goal.unitsDone) }
        return goal.unitsDone == 1 ? String(localized: "Einheit") : String(localized: "Einheiten")
    }

    /// Serie als Flammen-Kapsel; ohne Serie, aber mit erreichtem Ziel ein grüner Haken.
    @ViewBuilder
    private func badge(streak: Int, goal: CompositeGoalProgress) -> some View {
        if streak > 0 {
            Label(String(localized: "\(streak) Wo."), systemImage: "flame.fill")
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .labelStyle(FlameLabelStyle())
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .overlay(Capsule().strokeBorder(GravityColor.outline, lineWidth: 1))
                .accessibilityLabel(String(localized: "\(streak) Wochen Serie"))
        } else if goal.isReached {
            StatusChip(title: String(localized: "Ziel erreicht"), systemImage: "checkmark", isActive: true)
        }
    }
}

/// Eine Zeile je Baustein: Name, Stand („2 / 3“, „Sa offen“, „erledigt“) und Segment-Balken.
struct GoalPartRow: View {
    let part: WeeklyGoalPart

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(part.activity.name)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer(minLength: GravitySpacing.xSmall)
                Text(value)
                    .font(.gravity(.subheadline))
                    .monospacedDigit()
                    .foregroundStyle(part.isReached ? GravityColor.Status.success : GravityColor.textSecondary)
            }
            SegmentBar(total: part.target, filled: part.cappedDone, color: part.activity.color)
        }
        .accessibilityElement(children: .combine)
    }

    private static let weekdayShort = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    private var value: String {
        if part.target == 1 {
            if part.isReached { return String(localized: "erledigt") }
            if part.plannedWeekdays.count == 1, let weekday = part.plannedWeekdays.first {
                return String(localized: "\(Self.weekdayShort[weekday]) offen")
            }
            return String(localized: "offen")
        }
        return "\(part.done) / \(part.target)"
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

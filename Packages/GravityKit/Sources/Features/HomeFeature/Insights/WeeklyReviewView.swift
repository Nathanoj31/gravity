import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Wochenrückblick: Einheiten, Dauer, Volumen, Sätze je Muskel, Bestleistungen und Vergleich zur Vorwoche (AN-06).
struct WeeklyReviewView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var weekOffset = 0
    @State private var storyWeek: StoryWeek?

    var body: some View {
        SkeletonGate(.detail, title: "Wochenrückblick") {
            page
        }
        .fullScreenCover(item: $storyWeek) { week in
            WeekStoryView(weekContaining: week.start) { storyWeek = nil }
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let date = analytics.calendar.date(byAdding: .weekOfYear, value: weekOffset, to: .now) ?? .now
        let review = analytics.weeklyReview(containing: date)
        let stats = review.stats
        let comparison = review.comparison
        DetailScreen("Wochenrückblick") {
            weekSwitcher(review.weekStart, calendar: analytics.calendar)

            if stats.workouts > 0 {
                // Gut sichtbarer Einstieg: jede Woche lässt sich jederzeit (wieder) als Story abspielen.
                StoryTeaserCard(
                    eyebrow: String(localized: "Wochen-Rückblick"),
                    title: "KW \(analytics.calendar.component(.weekOfYear, from: review.weekStart))",
                    summary: GravityFormat.count(stats.workouts, "Training", "Trainings") + " · " + GravityFormat.volume(stats.volume),
                    colors: [StoryTheme.violet.background, StoryTheme.red.background]
                ) {
                    storyWeek = StoryWeek(start: review.weekStart)
                }
            }

            TileGrid {
                GravityTile(
                    title: "Trainings",
                    value: "\(stats.workouts)",
                    subtitle: difference(comparison.workoutDifference),
                    accent: GravityColor.accent,
                    showsDisclosure: false
                )
                GravityTile(
                    title: "Dauer",
                    value: GravityFormat.duration(stats.duration),
                    subtitle: comparison.durationChange.map { "\(DashboardFormat.percentChange($0)) zur Vorwoche" },
                    accent: GravityColor.cardio,
                    showsDisclosure: false
                )
                GravityTile(
                    title: "Volumen",
                    value: GravityFormat.volume(stats.volume),
                    subtitle: comparison.volumeChange.map { "\(DashboardFormat.percentChange($0)) zur Vorwoche" },
                    subtitleColor: comparison.volumeChange.map(DashboardFormat.changeColor),
                    accent: GravityColor.strength,
                    showsDisclosure: false
                )
                GravityTile(
                    title: "Bestleistungen",
                    value: "\(stats.personalRecords)",
                    subtitle: GravityFormat.count(stats.workingSets, "Arbeitssatz", "Arbeitssätze"),
                    accent: GravityColor.warning,
                    showsDisclosure: false
                )
            }

            MuscleSetsComparison(current: stats.setsPerMuscle, previous: comparison.previous.setsPerMuscle)

            if stats.workouts == 0 {
                PanelEmptyState("Keine Trainings in dieser Woche", systemImage: "calendar")
            }
        }
        .toolbar {
            if stats.workouts > 0 {
                ScreenActionToolbarItem("Als Story ansehen", systemImage: "play.circle") {
                    storyWeek = StoryWeek(start: review.weekStart)
                }
            }
        }
    }

    private func weekSwitcher(_ start: Date, calendar: Calendar) -> some View {
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        return HStack {
            Button("Vorherige Woche", systemImage: "chevron.left") { weekOffset -= 1 }
                .labelStyle(.iconOnly)
            Spacer()
            VStack(spacing: 2) {
                Text("KW \(calendar.component(.weekOfYear, from: start))")
                    .font(.gravity(.headline))
                Text("\(GravityFormat.day(start)) – \(GravityFormat.day(end))")
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer()
            Button("Nächste Woche", systemImage: "chevron.right") { weekOffset += 1 }
                .labelStyle(.iconOnly)
                .disabled(weekOffset >= 0)
        }
        .font(.gravity(.title3))
    }

    private func difference(_ value: Int) -> String {
        switch value {
        case 0: "wie Vorwoche"
        case let more where more > 0: "+\(more) zur Vorwoche"
        default: "−\(-value) zur Vorwoche"
        }
    }
}

/// Woche, für die der Wochen-Rückblick als Story geöffnet wird.
private struct StoryWeek: Identifiable {
    let start: Date

    var id: Date { start }
}

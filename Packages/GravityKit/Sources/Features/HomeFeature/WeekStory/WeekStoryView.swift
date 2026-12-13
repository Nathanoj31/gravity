import Analytics
import DesignSystem
import Persistence
import SwiftData
import SwiftUI

/// Wochen-Rückblick als Story: ein Mini-Wrapped mit Bestleistungen, Volumen und Muskel der Woche (AN-06).
///
/// Erscheint sonntags und montags als Karte auf Home, nach der Sonntags-Mitteilung und auf
/// der Seite „Wochenrückblick“. Aufbau und Bausteine wie Gravity Wrapped (`StoryPager`).
public struct WeekStoryView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @Environment(\.dismiss) private var dismiss
    @State private var current: WeekStoryPage?
    private let date: Date
    private let onClose: (() -> Void)?

    /// - Parameters:
    ///   - date: ein Tag der gewünschten Woche.
    ///   - onClose: schließt die Story; ohne Angabe über `dismiss`.
    public init(weekContaining date: Date, onClose: (() -> Void)? = nil) {
        self.date = date
        self.onClose = onClose
    }

    public var body: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        Group {
            if let review = analytics.weekInReview(containing: date, weeklyTarget: weeklyTarget) {
                // Kein „gesehen“-Merker: die Story lässt sich beliebig oft abspielen.
                // Die Karte auf Home verschwindet nur über ihr ×.
                story(review)
            } else {
                emptyState
            }
        }
    }

    private func story(_ review: WeekInReview) -> some View {
        let pages = WeekStoryPage.pages(for: review)
        return StoryPager(pages: pages, current: $current, theme: \.theme, onClose: close) {
            Text("Wochen-Rückblick · \(WeekStoryText.weekTitle(review))")
        } content: { page, isActive in
            WeekStoryPageView(
                page: page,
                context: WeekStoryContext(review: review, theme: page.theme, isActive: isActive),
                onReplay: { StoryNavigation.scroll($current, to: pages.first) },
                onClose: close
            )
        }
    }

    private var emptyState: some View {
        ZStack {
            StoryBackdrop(theme: .night, seed: 0, isActive: true)
            PanelEmptyState(
                "Keine Trainings in dieser Woche",
                message: "Sobald du trainierst, entsteht hier dein Wochen-Rückblick.",
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                isFramed: false
            )
            .padding(GravitySpacing.screenHorizontal)
        }
        .overlay(alignment: .top) {
            StoryHeader(pageCount: 0, activeIndex: 0, ink: .white, onClose: close) {
                Text("Wochen-Rückblick")
            }
        }
        .statusBarHidden()
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }
}

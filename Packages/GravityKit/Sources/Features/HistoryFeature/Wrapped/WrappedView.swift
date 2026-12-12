import Analytics
import DesignSystem
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Gravity Wrapped: Jahresrückblick als Story aus Vollbild-Seiten, vertikal zum Durchwischen (AN-12).
struct WrappedView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int
    @State private var current: WrappedPage?
    private let onClose: (() -> Void)?

    /// - Parameters:
    ///   - year: Jahr, mit dem der Rückblick startet; ohne Angabe das laufende Jahr.
    ///   - onClose: Schließt den Rückblick. Ohne Angabe über `dismiss`.
    init(year: Int? = nil, onClose: (() -> Void)? = nil) {
        _year = State(initialValue: year ?? Calendar.gravity.component(.year, from: .now))
        self.onClose = onClose
    }

    var body: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let years = analytics.reviewYears
        Group {
            if let review = analytics.yearInReview(year, weeklyTarget: weeklyTarget) {
                story(review, years: years)
            } else {
                emptyState(years: years)
            }
        }
        .onAppear {
            if let latest = years.first, !years.contains(year) { year = latest }
        }
        .onChange(of: year) { current = nil }
    }

    // MARK: Story

    private func story(_ review: YearInReview, years: [Int]) -> some View {
        let pages = WrappedPage.pages(for: review)
        return StoryPager(pages: pages, current: $current, theme: \.theme, onClose: close) {
            yearTitle(years: years)
        } content: { page, isActive in
            WrappedPageView(
                page: page,
                context: WrappedContext(review: review, theme: page.theme, isActive: isActive, weeklyTarget: weeklyTarget),
                onReplay: { StoryNavigation.scroll($current, to: pages.first) },
                onClose: close
            )
        }
        .id(year)
    }

    private func emptyState(years: [Int]) -> some View {
        ZStack {
            StoryBackdrop(theme: .night, seed: 0, isActive: true)
            PanelEmptyState(
                "Noch kein Rückblick",
                message: String(localized: "Für \(String(year)) gibt es noch keine abgeschlossenen Trainings."),
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                isFramed: false
            )
            .padding(GravitySpacing.screenHorizontal)
        }
        .overlay(alignment: .top) {
            StoryHeader(pageCount: 0, activeIndex: 0, ink: .white, onClose: close) {
                yearTitle(years: years)
            }
        }
        .statusBarHidden()
    }

    // MARK: Kopfzeile

    @ViewBuilder
    private func yearTitle(years: [Int]) -> some View {
        let title = Text("Gravity Wrapped \(String(year))")
        if years.count > 1 {
            Menu {
                ForEach(years, id: \.self) { option in
                    Button(String(option)) { year = option }
                }
            } label: {
                HStack(spacing: 4) {
                    title
                    Image(systemName: "chevron.down").font(.gravity(.caption, weight: .heavy))
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else {
            title
        }
    }

    // MARK: Aktionen

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }
}

import Analytics
import DesignSystem
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Gravity Wrapped: Jahresrückblick als Story aus Vollbild-Seiten, vertikal zum Durchwischen (AN-12).
/// Mit `month` dieselbe Story für einen Kalendermonat (Monats-Wrapped, AN-22).
struct WrappedView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int
    @State private var month: ReviewMonth?
    @State private var current: WrappedPage?
    private let onClose: (() -> Void)?

    /// - Parameters:
    ///   - year: Jahr, mit dem der Rückblick startet; ohne Angabe das laufende Jahr.
    ///   - month: Monat für das Monats-Wrapped; dann gilt `year` nicht.
    ///   - onClose: Schließt den Rückblick. Ohne Angabe über `dismiss`.
    init(year: Int? = nil, month: ReviewMonth? = nil, onClose: (() -> Void)? = nil) {
        _year = State(initialValue: year ?? month?.year ?? Calendar.gravity.component(.year, from: .now))
        _month = State(initialValue: month)
        self.onClose = onClose
    }

    var body: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let years = analytics.reviewYears
        let review = month.map { analytics.monthInReview($0, weeklyTarget: weeklyTarget) }
            ?? analytics.yearInReview(year, weeklyTarget: weeklyTarget)
        Group {
            if let review {
                story(review, years: years, months: analytics.reviewMonths)
            } else {
                emptyState(years: years, months: analytics.reviewMonths)
            }
        }
        .onAppear {
            if month == nil, let latest = years.first, !years.contains(year) { year = latest }
        }
        .onChange(of: year) { current = nil }
        .onChange(of: month) { current = nil }
    }

    // MARK: Story

    private func story(_ review: YearInReview, years: [Int], months: [ReviewMonth]) -> some View {
        let pages = WrappedPage.pages(for: review)
        return StoryPager(pages: pages, current: $current, theme: \.theme, onClose: close) {
            title(years: years, months: months)
        } content: { page, isActive in
            WrappedPageView(
                page: page,
                context: WrappedContext(review: review, theme: page.theme, isActive: isActive, weeklyTarget: weeklyTarget),
                onReplay: { StoryNavigation.scroll($current, to: pages.first) },
                onClose: close
            )
        }
        .id(month?.id ?? year)
    }

    private func emptyState(years: [Int], months: [ReviewMonth]) -> some View {
        ZStack {
            StoryBackdrop(theme: .night, seed: 0, isActive: true)
            PanelEmptyState(
                "Noch kein Rückblick",
                message: String(localized: "Für \(periodName) gibt es noch keine abgeschlossenen Trainings."),
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                isFramed: false
            )
            .padding(GravitySpacing.screenHorizontal)
        }
        .overlay(alignment: .top) {
            StoryHeader(pageCount: 0, activeIndex: 0, ink: .white, onClose: close) {
                title(years: years, months: months)
            }
        }
        .statusBarHidden()
    }

    // MARK: Kopfzeile

    private var periodName: String {
        month.map { "\(WrappedText.monthName($0.month)) \(String($0.year))" } ?? String(year)
    }

    /// Titel mit Auswahl: Jahre beim Jahresrückblick, die letzten Monate beim Monats-Wrapped.
    @ViewBuilder
    private func title(years: [Int], months: [ReviewMonth]) -> some View {
        let title = Text("Gravity Wrapped \(periodName)")
        let hasChoice = month == nil ? years.count > 1 : months.count > 1
        if hasChoice {
            Menu {
                if month == nil {
                    ForEach(years, id: \.self) { option in
                        Button(String(option)) { year = option }
                    }
                } else {
                    ForEach(months.prefix(12)) { option in
                        Button("\(WrappedText.monthName(option.month)) \(String(option.year))") { month = option }
                    }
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

/// Monats-Wrapped zum Öffnen von außerhalb des Verlaufs, z. B. von der Home-Karte (AN-22).
public struct MonthWrappedView: View {
    private let month: ReviewMonth
    private let onClose: () -> Void

    public init(month: ReviewMonth, onClose: @escaping () -> Void) {
        self.month = month
        self.onClose = onClose
    }

    public var body: some View {
        WrappedView(month: month, onClose: onClose)
    }
}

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
        let review = analytics.yearInReview(year, weeklyTarget: weeklyTarget)
        Group {
            if let review {
                story(review)
            } else {
                emptyState
            }
        }
        .overlay(alignment: .top) {
            header(years: years, pages: review.map(WrappedPage.pages(for:)) ?? [])
        }
        .statusBarHidden()
        .onAppear {
            if let latest = years.first, !years.contains(year) { year = latest }
        }
        .onChange(of: year) { current = nil }
    }

    // MARK: Story

    private func story(_ review: YearInReview) -> some View {
        let pages = WrappedPage.pages(for: review)
        let active = current ?? pages.first
        return ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(pages, id: \.self) { page in
                    WrappedPageView(
                        page: page,
                        context: WrappedContext(
                            review: review,
                            theme: page.theme,
                            isActive: page == active,
                            weeklyTarget: weeklyTarget
                        ),
                        onReplay: { scroll(to: pages.first) },
                        onClose: close
                    )
                    .containerRelativeFrame([.horizontal, .vertical])
                    .contentShape(.rect)
                    .onTapGesture { advance(from: page, in: pages) }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $current)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea()
        .background(WrappedTheme.night.background)
        .sensoryFeedback(.selection, trigger: current)
        .id(year)
    }

    private var emptyState: some View {
        ZStack {
            WrappedBackdrop(theme: .night, seed: 0, isActive: true)
            PanelEmptyState(
                "Noch kein Rückblick",
                message: String(localized: "Für \(String(year)) gibt es noch keine abgeschlossenen Trainings."),
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                isFramed: false
            )
            .padding(GravitySpacing.screenHorizontal)
        }
    }

    // MARK: Kopfzeile

    /// Fortschritt wie bei einer Story, darunter Jahr und Schließen. Ohne Hintergrund, damit nichts die Farbseite unterbricht.
    private func header(years: [Int], pages: [WrappedPage]) -> some View {
        let active = current ?? pages.first
        let ink = active?.theme.ink ?? .white
        let activeIndex = active.flatMap { pages.firstIndex(of: $0) } ?? 0
        return VStack(spacing: GravitySpacing.small) {
            if pages.count > 1 {
                HStack(spacing: 4) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(ink.opacity(index <= activeIndex ? 0.95 : 0.25))
                            .frame(height: 3)
                    }
                }
                .animation(.easeOut(duration: 0.25), value: activeIndex)
                .accessibilityElement()
                .accessibilityLabel("Seite \(activeIndex + 1) von \(pages.count)")
            }
            HStack {
                yearTitle(years: years)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(ink.opacity(0.16), in: .circle)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, GravitySpacing.medium)
        .padding(.top, GravitySpacing.xSmall)
        .animation(.easeInOut(duration: 0.3), value: active)
    }

    @ViewBuilder
    private func yearTitle(years: [Int]) -> some View {
        let title = Text("Gravity Wrapped \(String(year))").font(.subheadline.weight(.heavy))
        if years.count > 1 {
            Menu {
                ForEach(years, id: \.self) { option in
                    Button(String(option)) { year = option }
                }
            } label: {
                HStack(spacing: 4) {
                    title
                    Image(systemName: "chevron.down").font(.caption.weight(.heavy))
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

    private func scroll(to page: WrappedPage?) {
        withAnimation(.smooth(duration: 0.6)) { current = page }
    }

    /// Antippen blättert weiter, wie bei einer Story.
    private func advance(from page: WrappedPage, in pages: [WrappedPage]) {
        guard let index = pages.firstIndex(of: page), pages.indices.contains(index + 1) else { return }
        scroll(to: pages[index + 1])
    }
}

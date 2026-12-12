import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Ergebnis der Schnellsuche. Der AppRouter entscheidet, welche Ansicht es öffnet.
public enum SearchResult: Hashable, Sendable {
    case exercise(UUID)
    case workout(UUID)
}

/// Was die Suche durchsucht; Filter-Pillen oben (Variante 19A vom 09.12.2026).
enum SearchScope: CaseIterable, Hashable {
    case all
    case exercises
    case workouts

    var title: String {
        switch self {
        case .all: String(localized: "Alle")
        case .exercises: String(localized: "Übungen")
        case .workouts: String(localized: "Trainings")
        }
    }
}

/// Schnellsuche über Übungen und vergangene Trainings (NAV-02).
///
/// Ohne Suchbegriff: Filter, letzte Suchen und zuletzt trainiert (Variante 19A vom 09.12.2026).
/// Mit Suchbegriff: der beste Treffer groß oben, darunter Übungen und Trainings mit Anzahl (Variante 20A).
public struct SearchView: View {
    private let onSelect: @MainActor (SearchResult) -> Void

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var query = ""
    @State private var scope = SearchScope.all
    @AppStorage(RecentSearches.storageKey) private var recentData = ""

    public init(onSelect: @escaping @MainActor (SearchResult) -> Void) {
        self.onSelect = onSelect
    }

    public var body: some View {
        SkeletonGate(.list, title: "Suche") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        GravityScreen("Suche") {
            PillSelector(SearchScope.allCases, selection: $scope) { $0.title }
            if isQueryEmpty {
                suggestions
            } else if matchingExercises.isEmpty && matchingWorkouts.isEmpty {
                PanelEmptyState(
                    "Keine Treffer",
                    message: String(localized: "Für „\(query)“ gibt es keine Übung und kein Training."),
                    systemImage: "magnifyingglass",
                    isFramed: false
                )
                .padding(.top, GravitySpacing.xLarge)
            } else {
                results
            }
        }
        .searchable(text: $query, prompt: "Übungen, Trainings")
        .onSubmit(of: .search) { remember(query) }
        .scrollDismissesKeyboard(.immediately)
    }

    private var isQueryEmpty: Bool {
        query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: Vorschläge

    @ViewBuilder
    private var suggestions: some View {
        let recentSearches = RecentSearches(data: recentData).terms
        let recent = scope == .exercises ? [] : Array(workouts.prefix(5))
        let favorites = scope == .workouts ? [] : exercises.filter(\.isFavorite)
        if recentSearches.isEmpty && recent.isEmpty && favorites.isEmpty {
            PanelEmptyState(
                "Schnellsuche",
                message: "Übungen und vergangene Trainings finden, nach Name, Übung oder Monat.",
                systemImage: "magnifyingglass",
                tint: GravityColor.Status.neutral,
                isFramed: false
            )
            .padding(.top, GravitySpacing.xLarge)
        }
        if !recentSearches.isEmpty {
            section("Zuletzt gesucht") {
                ForEach(recentSearches, id: \.self) { recentSearchRow($0) }
            }
        }
        if !recent.isEmpty {
            section("Zuletzt trainiert") {
                ForEach(recent) { workoutRow($0) }
            }
        }
        if !favorites.isEmpty {
            section("Favoriten") {
                ForEach(favorites) { exerciseRow($0) }
            }
        }
    }

    private func recentSearchRow(_ term: String) -> some View {
        HStack(spacing: GravitySpacing.small) {
            Button {
                query = term
            } label: {
                HStack(spacing: GravitySpacing.small) {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(GravityColor.textTertiary)
                        .frame(width: 24)
                    Text(term)
                        .font(.gravity(.body))
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Button("Entfernen", systemImage: "xmark") {
                withAnimation(.snappy) { updateRecent { $0.remove(term) } }
            }
            .labelStyle(.iconOnly)
            .font(.gravity(.footnote, weight: .semibold))
            .foregroundStyle(GravityColor.textTertiary)
            .buttonStyle(.plain)
        }
    }

    // MARK: Treffer

    @ViewBuilder
    private var results: some View {
        let foundExercises = matchingExercises
        let foundWorkouts = matchingWorkouts
        let top = topHit(exercises: foundExercises, workouts: foundWorkouts)
        if let top {
            topHitCard(top)
        }
        let otherExercises = foundExercises.filter { top != SearchResult.exercise($0.id) }
        let otherWorkouts = foundWorkouts.filter { top != SearchResult.workout($0.id) }
        if !otherExercises.isEmpty {
            section(groupTitle(String(localized: "Übungen"), count: otherExercises.count, hasTop: top != nil)) {
                ForEach(otherExercises) { exerciseRow($0) }
            }
        }
        if !otherWorkouts.isEmpty {
            section(groupTitle(String(localized: "Trainings"), count: otherWorkouts.count, hasTop: top != nil)) {
                ForEach(otherWorkouts) { workoutRow($0) }
            }
        }
    }

    /// „Übungen · 2 weitere“ unter dem Top-Treffer, sonst „Übungen · 2“.
    private func groupTitle(_ title: String, count: Int, hasTop: Bool) -> String {
        hasTop ? String(localized: "\(title) · \(count) weitere") : "\(title) · \(count)"
    }

    /// Bester Treffer: eine Übung, deren Name mit dem Suchbegriff beginnt, sonst die erste Übung, sonst das neueste Training.
    private func topHit(exercises: [Exercise], workouts: [Workout]) -> SearchResult? {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let prefixed = exercises.first { $0.name.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive, .anchored]) != nil }
        if let exercise = prefixed ?? exercises.first { return .exercise(exercise.id) }
        return workouts.first.map { .workout($0.id) }
    }

    @ViewBuilder
    private func topHitCard(_ hit: SearchResult) -> some View {
        switch hit {
        case .exercise(let id):
            if let exercise = exercises.first(where: { $0.id == id }) {
                hitCard(
                    kind: String(localized: "Top-Treffer · Übung"),
                    title: exercise.name,
                    subtitle: "\(exercise.equipment.displayName) · \(exercise.kind.displayName)",
                    result: hit
                ) {
                    ExerciseThumbnail(
                        primary: exercise.muscles(.primary),
                        secondary: exercise.muscles(.secondary),
                        kind: exercise.kind,
                        size: 52
                    )
                }
            }
        case .workout(let id):
            if let workout = workouts.first(where: { $0.id == id }) {
                hitCard(
                    kind: String(localized: "Top-Treffer · Training"),
                    title: workout.displayTitle,
                    subtitle: GravityFormat.day(workout.startedAt),
                    result: hit
                ) {
                    PanelIcon(systemImage: "dumbbell.fill", tint: GravityColor.strength, size: 52)
                }
            }
        }
    }

    private func hitCard<Thumbnail: View>(
        kind: String,
        title: String,
        subtitle: String,
        result: SearchResult,
        @ViewBuilder thumbnail: () -> Thumbnail
    ) -> some View {
        Button {
            remember(query)
            onSelect(result)
        } label: {
            HStack(spacing: GravitySpacing.medium) {
                thumbnail()
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind)
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                    Text(title)
                        .font(.gravity(.title3, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(subtitle)
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                .lineLimit(1)
                Spacer(minLength: GravitySpacing.xSmall)
                Text(Self.actionTitle(for: result))
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(minHeight: 32)
                    .background(Color.white, in: .capsule)
            }
            .padding(GravitySpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelSurface()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var matchingExercises: [Exercise] {
        guard scope != .workouts else { return [] }
        return Array(exercises.filter { TextSearch.matches($0.name, query: query) }.prefix(30))
    }

    private var matchingWorkouts: [Workout] {
        guard scope != .exercises else { return [] }
        return Array(workouts.filter { workout in
            let names = workout.orderedExercises.compactMap { $0.exercise?.name }.joined(separator: " ")
            let text = "\(workout.title ?? "") \(names) \(GravityFormat.day(workout.startedAt)) \(GravityFormat.month(workout.startedAt))"
            return TextSearch.matches(text, query: query)
        }.prefix(30))
    }

    // MARK: Bausteine

    private func section<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader(title)
            GravityPanel {
                rows()
            }
        }
    }

    private func exerciseRow(_ exercise: Exercise) -> some View {
        Button {
            remember(query)
            onSelect(.exercise(exercise.id))
        } label: {
            HStack(spacing: GravitySpacing.small) {
                ExerciseThumbnail(
                    primary: exercise.muscles(.primary),
                    secondary: exercise.muscles(.secondary),
                    kind: exercise.kind,
                    size: 40
                )
                rowText(title: exercise.name, subtitle: "\(exercise.equipment.displayName) · \(exercise.kind.displayName)")
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func workoutRow(_ workout: Workout) -> some View {
        Button {
            remember(query)
            onSelect(.workout(workout.id))
        } label: {
            HStack(spacing: GravitySpacing.small) {
                PanelIcon(
                    systemImage: workout.isGymSession ? "dumbbell.fill" : "figure.run",
                    tint: workout.isGymSession ? GravityColor.strength : GravityColor.cardio,
                    size: 40
                )
                rowText(title: workout.displayTitle, subtitle: GravityFormat.day(workout.startedAt))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private static func actionTitle(for result: SearchResult) -> String {
        switch result {
        case .exercise: String(localized: "Verlauf")
        case .workout: String(localized: "Öffnen")
        }
    }

    private func remember(_ term: String) {
        updateRecent { $0.add(term) }
    }

    private func updateRecent(_ change: (inout RecentSearches) -> Void) {
        var recent = RecentSearches(data: recentData)
        change(&recent)
        recentData = recent.data
    }

    private func rowText(title: String, subtitle: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.gravity(.body, weight: .medium))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(subtitle)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .lineLimit(1)
            Spacer(minLength: GravitySpacing.xSmall)
            PanelChevron()
        }
    }
}

#Preview {
    NavigationStack {
        SearchView { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}

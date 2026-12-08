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

/// Schnellsuche über Übungen und vergangene Trainings (NAV-02).
///
/// Ohne Suchbegriff zeigt sie wie bei Bevel gleich etwas Nützliches: die letzten Trainings und
/// die Lieblingsübungen. Treffer stehen in Panels mit Vorschaubild bzw. Datum.
public struct SearchView: View {
    private let onSelect: @MainActor (SearchResult) -> Void

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var query = ""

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
        .scrollDismissesKeyboard(.immediately)
    }

    private var isQueryEmpty: Bool {
        query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: Vorschläge

    @ViewBuilder
    private var suggestions: some View {
        let recent = Array(workouts.prefix(5))
        let favorites = exercises.filter(\.isFavorite)
        if recent.isEmpty && favorites.isEmpty {
            PanelEmptyState(
                "Schnellsuche",
                message: "Übungen und vergangene Trainings finden, nach Name, Übung oder Monat.",
                systemImage: "magnifyingglass",
                tint: GravityColor.Status.neutral,
                isFramed: false
            )
            .padding(.top, GravitySpacing.xLarge)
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

    // MARK: Treffer

    @ViewBuilder
    private var results: some View {
        let foundExercises = matchingExercises
        let foundWorkouts = matchingWorkouts
        if !foundExercises.isEmpty {
            section("Übungen") {
                ForEach(foundExercises) { exerciseRow($0) }
            }
        }
        if !foundWorkouts.isEmpty {
            section("Trainings") {
                ForEach(foundWorkouts) { workoutRow($0) }
            }
        }
    }

    private var matchingExercises: [Exercise] {
        Array(exercises.filter { TextSearch.matches($0.name, query: query) }.prefix(30))
    }

    private var matchingWorkouts: [Workout] {
        Array(workouts.filter { workout in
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

    private func rowText(title: String, subtitle: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(subtitle)
                    .font(.footnote)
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

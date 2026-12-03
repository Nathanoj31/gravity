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

/// Schnellsuche über Übungen und vergangene Trainings (NAV-02). Pläne kommen mit M3 dazu.
public struct SearchView: View {
    private let onSelect: @MainActor (SearchResult) -> Void

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var query = ""

    public init(onSelect: @escaping @MainActor (SearchResult) -> Void) {
        self.onSelect = onSelect
    }

    public var body: some View {
        Group {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                ContentUnavailableView(
                    "Schnellsuche",
                    systemImage: "magnifyingglass",
                    description: Text("Übungen und vergangene Trainings finden.")
                )
            } else if matchingExercises.isEmpty && matchingWorkouts.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                results
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GravityColor.background)
        .navigationTitle("Suche")
        .searchable(text: $query, prompt: "Übungen, Trainings")
    }

    private var results: some View {
        List {
            if !matchingExercises.isEmpty {
                Section("Übungen") {
                    ForEach(matchingExercises) { exercise in
                        resultButton(.exercise(exercise.id), title: exercise.name, subtitle: exercise.kind.displayName)
                    }
                }
            }
            if !matchingWorkouts.isEmpty {
                Section("Trainings") {
                    ForEach(matchingWorkouts) { workout in
                        resultButton(.workout(workout.id), title: workout.displayTitle, subtitle: GravityFormat.day(workout.startedAt))
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var matchingExercises: [Exercise] {
        exercises.filter { TextSearch.matches($0.name, query: query) }
    }

    private var matchingWorkouts: [Workout] {
        Array(workouts.filter { workout in
            let names = workout.orderedExercises.compactMap { $0.exercise?.name }.joined(separator: " ")
            let text = "\(workout.title ?? "") \(names) \(GravityFormat.day(workout.startedAt)) \(GravityFormat.month(workout.startedAt))"
            return TextSearch.matches(text, query: query)
        }.prefix(30))
    }

    private func resultButton(_ result: SearchResult, title: String, subtitle: String) -> some View {
        Button {
            onSelect(result)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GravityColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        SearchView { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}

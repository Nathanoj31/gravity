import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Übersicht aller Übungen mit Suche, Favoriten und Archiv (EX-01, EX-04).
public struct ExerciseListView: View {
    private let repository: any ExerciseRepository

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @Query(GravityQueries.archivedExercises) private var archived: [Exercise]
    @State private var query = ""
    @State private var isCreating = false
    @State private var errorMessage: String?

    public init(repository: any ExerciseRepository) {
        self.repository = repository
    }

    public var body: some View {
        GravityList(backdrop: .starField) {
            if query.isEmpty {
                ExerciseSummaryHeader(exercises: exercises, archivedCount: archived.count)
                    .listHeaderRow()
            }
            ExerciseSections(exercises: exercises, query: query) { exercise in
                NavigationLink(value: ExerciseRoute.detail(exercise.id)) {
                    ExerciseRow(exercise: exercise)
                }
                .swipeActions(edge: .leading) { favoriteButton(for: exercise) }
                .swipeActions(edge: .trailing) { archiveButton(for: exercise) }
            }
            if !archived.isEmpty && query.isEmpty {
                Section {
                    NavigationLink(value: ExerciseRoute.archive) {
                        PanelItem(
                            String(localized: "Archiv"),
                            subtitle: GravityFormat.count(archived.count, String(localized: "Übung"), String(localized: "Übungen")),
                            systemImage: "archivebox.fill",
                            tint: GravityColor.textSecondary
                        )
                    }
                }
            }
        }
        .navigationTitle("Übungen")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $query, prompt: "Übung suchen")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Neue Übung", systemImage: "plus") { isCreating = true }
            }
        }
        .navigationDestination(for: ExerciseRoute.self) { route in
            destination(for: route)
        }
        .sheet(isPresented: $isCreating) {
            ExerciseEditorView(repository: repository, exercise: nil) { _ in }
        }
        .errorAlert($errorMessage)
    }

    @ViewBuilder
    private func destination(for route: ExerciseRoute) -> some View {
        switch route {
        case .detail(let id):
            if let exercise = (exercises + archived).first(where: { $0.id == id }) {
                ExerciseDetailView(exercise: exercise, repository: repository)
            }
        case .archive:
            ArchivedExercisesView(exercises: archived, repository: repository)
        }
    }

    private func favoriteButton(for exercise: Exercise) -> some View {
        Button {
            perform { try repository.setFavorite(!exercise.isFavorite, for: exercise) }
        } label: {
            Label(exercise.isFavorite ? "Kein Favorit" : "Favorit", systemImage: exercise.isFavorite ? "star.slash" : "star")
        }
        .tint(GravityColor.warning)
    }

    private func archiveButton(for exercise: Exercise) -> some View {
        Button {
            perform { try repository.setArchived(true, for: exercise) }
        } label: {
            Label("Archivieren", systemImage: "archivebox")
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Navigationsziele innerhalb der Übungsübersicht.
enum ExerciseRoute: Hashable {
    case detail(UUID)
    case archive
}

/// Archivierte Übungen; per Wischen wiederherstellbar.
struct ArchivedExercisesView: View {
    let exercises: [Exercise]
    let repository: any ExerciseRepository

    var body: some View {
        GravityList(backdrop: .starField) {
            ForEach(exercises) { exercise in
                NavigationLink(value: ExerciseRoute.detail(exercise.id)) {
                    ExerciseRow(exercise: exercise)
                }
                .swipeActions {
                    Button("Wiederherstellen", systemImage: "arrow.uturn.backward") {
                        try? repository.setArchived(false, for: exercise)
                    }
                    .tint(GravityColor.recovery)
                }
            }
        }
        .navigationTitle("Archiv")
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    NavigationStack {
        ExerciseListView(repository: SwiftDataExerciseRepository(context: container.mainContext))
    }
    .modelContainer(container)
    .gravityTheme()
}

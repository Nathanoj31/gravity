import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Übung auswählen, z. B. im Training (EX-04): Suche, Favoriten oben, neue Übung direkt anlegen.
public struct ExercisePickerView: View {
    private let repository: any ExerciseRepository
    private let onPick: @MainActor (Exercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @State private var query = ""
    @State private var isCreating = false

    public init(repository: any ExerciseRepository, onPick: @escaping @MainActor (Exercise) -> Void) {
        self.repository = repository
        self.onPick = onPick
    }

    public var body: some View {
        NavigationStack {
            List {
                if !query.isEmpty {
                    Button("„\(query)“ als neue Übung anlegen", systemImage: "plus.circle") { isCreating = true }
                }
                ExerciseSections(exercises: exercises, query: query) { exercise in
                    Button {
                        pick(exercise)
                    } label: {
                        ExerciseRow(exercise: exercise)
                    }
                    .buttonStyle(.plain)
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Übung wählen")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Übung suchen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Neue Übung", systemImage: "plus") { isCreating = true }
                }
            }
            .sheet(isPresented: $isCreating) {
                ExerciseEditorView(repository: repository, exercise: nil, initialName: query) { pick($0) }
            }
        }
        .gravityTheme()
    }

    private func pick(_ exercise: Exercise) {
        onPick(exercise)
        dismiss()
    }
}

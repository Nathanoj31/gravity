import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Ziele dieser Übung auf ihrer Detailseite, mit „Ziel setzen“ (AN-16).
struct ExerciseGoalsPanel: View {
    let exercise: Exercise
    let repository: any ExerciseRepository

    @AppStorage(TrainingGoals.storageKey) private var goals = TrainingGoals()
    @State private var editing: GoalEditorRequest?

    var body: some View {
        if !GoalMetric.options(for: exercise.kind).isEmpty {
            let own = goals.goals(for: exercise.id).sorted { $0.createdAt > $1.createdAt }
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                SectionHeader(String(localized: "Ziele"), actionTitle: String(localized: "Ziel setzen"), systemImage: "plus") {
                    editing = .new(exercise: exercise)
                }
                if own.isEmpty {
                    GravityPanel {
                        PanelButtonRow(
                            title: String(localized: "Ziel setzen"),
                            subtitle: String(localized: "Gravity schätzt aus deinem Verlauf, wann du es erreichst."),
                            systemImage: "flag.checkered",
                            tint: GravityColor.Data.records
                        ) {
                            editing = .new(exercise: exercise)
                        }
                    }
                } else {
                    GravityCardStack {
                        ForEach(own) { goal in
                            NavigationLink {
                                GoalDetailView(goalID: goal.id, repository: repository)
                            } label: {
                                GravityCard {
                                    GoalCard(
                                        progress: GoalReport.progress(for: goal, exercise: exercise),
                                        exerciseName: exercise.name,
                                        kind: exercise.kind
                                    )
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .sheet(item: $editing) { request in
                GoalEditorSheet(request: request, repository: repository)
            }
        }
    }
}

import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Ziele mit Prognose (AN-17): offene Ziele mit Fortschritt und geschätztem Datum, darunter die geschafften.
///
/// Ziele liegen als JSON in den Einstellungen (`TrainingGoals`), die Werte kommen aus dem Verlauf der Übung.
public struct GoalsView: View {
    private let repository: any ExerciseRepository

    @Environment(\.modelContext) private var context
    @AppStorage(TrainingGoals.storageKey) private var goals = TrainingGoals()
    /// Neu zählt, sobald sich ein Training ändert, damit Bestwerte und Prognosen frisch sind.
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var editing: GoalEditorRequest?

    public init(repository: any ExerciseRepository) {
        self.repository = repository
    }

    public var body: some View {
        let statuses = GoalReport.statuses(for: goals.items, in: context)
        let open = statuses.filter { $0.goal.achievedAt == nil && $0.newlyAchievedAt == nil }
            .sorted { $0.goal.createdAt < $1.goal.createdAt }
        let achieved = statuses.filter { $0.goal.achievedAt != nil || $0.newlyAchievedAt != nil }
            .sorted { $0.achievedDate > $1.achievedDate }
        GravityScreen("Ziele") {
            if statuses.isEmpty {
                PanelEmptyState(
                    "Noch keine Ziele",
                    message: String(localized: "Setz dir ein Ziel wie „100 kg Bankdrücken“ oder „Front Lever 10 s“.")
                        + " " + String(localized: "Gravity schätzt aus deinem Verlauf, wann du es erreichst."),
                    systemImage: "flag.checkered",
                    tint: GravityColor.Data.records,
                    buttonTitle: String(localized: "Ziel setzen")
                ) {
                    editing = .new(exercise: nil)
                }
            } else {
                if !open.isEmpty {
                    section(String(localized: "Offen"), statuses: open)
                }
                if !achieved.isEmpty {
                    section(String(localized: "Geschafft"), statuses: achieved)
                }
                PanelNote(
                    text: String(localized: "Die Prognose nimmt dein Tempo der letzten 4 Monate (bester sauberer Satz je Training)")
                        + " " + String(localized: "und schreibt es fort.")
                        + " " + String(localized: "Gewichtsziele rechnen Sätze mit mehr Wdh. per Epley um."),
                    systemImage: "info.circle"
                )
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Ziel setzen", systemImage: "plus") { editing = .new(exercise: nil) }
                    .tint(GravityColor.textPrimary)
            }
        }
        .navigationDestination(for: GoalRoute.self) { route in
            switch route {
            case .goal(let id):
                GoalDetailView(goalID: id, repository: repository)
            }
        }
        .sheet(item: $editing) { request in
            GoalEditorSheet(request: request, repository: repository)
        }
        .task(id: workouts.count) {
            goals.recordAchievements(GoalReport.statuses(for: goals.items, in: context))
        }
    }

    private func section(_ title: String, statuses: [GoalStatus]) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader(title)
            GravityCardStack {
                ForEach(statuses) { status in
                    NavigationLink(value: GoalRoute.goal(status.id)) {
                        GravityCard {
                            GoalCard(progress: status.progress, exerciseName: status.exercise?.name, kind: status.exercise?.kind)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private extension GoalStatus {
    /// Gespeichertes oder gerade erkanntes Datum, für die Sortierung der geschafften Ziele.
    var achievedDate: Date {
        goal.achievedAt ?? newlyAchievedAt ?? .distantPast
    }
}

/// Ziele innerhalb der Zielübersicht.
enum GoalRoute: Hashable {
    case goal(UUID)
}

/// Was der Ziel-Editor öffnet: neues Ziel (optional schon mit Übung) oder ein vorhandenes.
enum GoalEditorRequest: Identifiable {
    case new(exercise: Exercise?)
    case edit(TrainingGoal)

    var id: String {
        switch self {
        case .new(let exercise): "new-\(exercise?.id.uuidString ?? "")"
        case .edit(let goal): goal.id.uuidString
        }
    }
}

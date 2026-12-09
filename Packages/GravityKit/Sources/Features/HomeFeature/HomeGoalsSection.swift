import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Offene Ziele mit Prognose auf Home (AN-17), höchstens drei, jedes als eigene Karte; ein Tipp öffnet die Zielübersicht.
struct HomeGoalsSection: View {
    /// Ändert sich nach jedem Training, damit Bestwerte und Prognosen neu rechnen.
    let workoutCount: Int
    let onAction: @MainActor (HomeAction) -> Void

    @Environment(\.modelContext) private var context
    @AppStorage(TrainingGoals.storageKey) private var goals = TrainingGoals()

    var body: some View {
        let open = goals.open
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader(String(localized: "Ziele"), actionTitle: String(localized: "Alle")) {
                onAction(.openGoals)
            }
            if open.isEmpty {
                GravityPanel {
                    PanelButtonRow(
                        title: goals.items.isEmpty ? String(localized: "Ziel mit Prognose setzen") : String(localized: "Alle Ziele geschafft"),
                        subtitle: goals.items.isEmpty
                            ? String(localized: "Z. B. 100 kg Bank oder Front Lever 10 s")
                            : String(localized: "Zeit für ein neues Ziel?"),
                        systemImage: "flag.checkered",
                        tint: GravityColor.Data.records
                    ) {
                        onAction(.openGoals)
                    }
                }
            } else {
                // Jedes Ziel als eigene Karte wie in der Zielübersicht (Jonathans Wahl), nicht in einem Panel.
                let statuses = GoalReport.statuses(for: Array(open.prefix(3)), in: context)
                GravityCardStack {
                    ForEach(statuses) { status in
                        Button {
                            onAction(.openGoals)
                        } label: {
                            GravityCard {
                                GoalCard(progress: status.progress, exerciseName: status.exercise?.name, kind: status.exercise?.kind, isCompact: true)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .task(id: workoutCount) {
            goals.recordAchievements(GoalReport.statuses(for: goals.open, in: context))
        }
    }
}

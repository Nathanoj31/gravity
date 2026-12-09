import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Offene Ziele mit Prognose auf Home (AN-16), höchstens drei; ein Tipp öffnet die Zielübersicht.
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
                let statuses = GoalReport.statuses(for: Array(open.prefix(3)), in: context)
                Button {
                    onAction(.openGoals)
                } label: {
                    VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                        ForEach(Array(statuses.enumerated()), id: \.element.id) { index, status in
                            if index > 0 {
                                Rectangle()
                                    .fill(GravityColor.hairline)
                                    .frame(height: 1)
                            }
                            GoalCard(progress: status.progress, exerciseName: status.exercise?.name, kind: status.exercise?.kind, isCompact: true)
                        }
                    }
                    .padding(GravitySpacing.medium)
                    .panelSurface()
                }
                .buttonStyle(.plain)
            }
        }
        .task(id: workoutCount) {
            goals.recordAchievements(GoalReport.statuses(for: goals.open, in: context))
        }
    }
}

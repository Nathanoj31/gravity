import Analytics
import DesignSystem
import Domain
import Persistence
import ProgressionEngine
import SwiftData
import SwiftUI

/// Stufen eines Skills mit Ziel, Bestwert und Stand (CA-01). Ein Tipp auf eine Stufe öffnet ihre Übung.
struct SkillDetailView: View {
    let skillID: String

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]

    var body: some View {
        let report = SkillReport(exercises: exercises)
        if let progress = report.progress(of: skillID) {
            DetailScreen(progress.skill.name) {
                hero(progress)
            } content: {
                GravityPanel(
                    String(localized: "Stufen"),
                    footer: String(localized: "Geschafft ist eine Stufe, wenn du in einem Training das Ziel in sauberen Sätzen ohne Band schaffst.")
                ) {
                    ForEach(progress.stages, id: \.stage.id) { stage in
                        if let id = report.exerciseIDs[stage.stage.id] {
                            NavigationLink(value: ExerciseRoute.detail(id)) {
                                StageRow(progress: stage)
                            }
                            .buttonStyle(.plain)
                        } else {
                            StageRow(progress: stage)
                        }
                    }
                }
            }
        }
    }

    private func hero(_ progress: SkillProgress) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xxSmall) {
                Text("\(progress.achievedCount)")
                    .font(GravityFont.heroValue)
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
                Text("von \(progress.stages.count) Stufen")
                    .font(GravityFont.heroUnit)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            SkillConstellation(progress: progress, nodeSize: 36)
        }
    }
}

/// Zeile einer Stufe: Stern, Name, Ziel und Bestwert, Stand.
private struct StageRow: View {
    let progress: SkillStageProgress

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            SkillNode(state: progress.state, progress: progress.progress, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(progress.stage.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(progress.state == .locked ? GravityColor.textSecondary : GravityColor.textPrimary)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
                Text(SkillText.state(progress.state))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(progress.state.isAchieved ? GravityColor.highlight : GravityColor.textTertiary)
            }
            Spacer(minLength: GravitySpacing.xSmall)
        }
        .contentShape(.rect)
    }

    private var detail: String {
        let goal = String(localized: "Ziel \(SkillText.goal(progress.stage.goal))")
        guard let best = SkillText.best(progress) else { return goal }
        return String(localized: "\(goal) · Bestwert \(best)")
    }
}

import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Auf der Übungsseite: zu welchem Skill und welcher Stufe die Übung gehört und was ihr Ziel ist (CA-01).
struct SkillStagePanel: View {
    let exercise: Exercise

    var body: some View {
        if let match = SkillCatalog.stage(withID: exercise.skillStageRaw) {
            let skill = match.skill
            let index = match.index
            let stage = skill.stages[index]
            GravityPanel(String(localized: "Skill")) {
                PanelRow(
                    skill.name,
                    value: String(localized: "Stufe \(index + 1) von \(skill.stages.count)"),
                    systemImage: "sparkles",
                    color: GravityColor.highlight
                )
                PanelRow(String(localized: "Ziel"), value: SkillText.goal(stage.goal), systemImage: "target", color: GravityColor.textSecondary)
                if index + 1 < skill.stages.count {
                    PanelRow(
                        String(localized: "Danach"),
                        value: skill.stages[index + 1].name,
                        systemImage: "arrow.right",
                        color: GravityColor.textSecondary
                    )
                }
            }
        }
    }
}

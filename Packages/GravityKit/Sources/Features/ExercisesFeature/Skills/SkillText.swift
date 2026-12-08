import DesignSystem
import Domain
import ProgressionEngine
import SwiftUI

/// Texte für Skill-Ziele und -Stände.
enum SkillText {
    /// „3 × 15 s“ bzw. „3 × 8 Wdh.“, bei einem Satz ohne „1 ×“.
    static func goal(_ goal: SkillGoal) -> String {
        let value = self.value(goal.target, metric: goal.metric)
        return goal.sets > 1 ? "\(goal.sets) × \(value)" : value
    }

    /// Ein Wert passend zur Kennzahl: „15 s“ bzw. „8 Wdh.“.
    static func value(_ value: Double, metric: SkillGoal.Metric) -> String {
        if case .reps = metric { return String(localized: "\(Int(value.rounded())) Wdh.") }
        if value >= 60 { return GravityFormat.clock(value) }
        return String(localized: "\(Int(value.rounded())) s")
    }

    /// Beste Einheit, z. B. „12 s · 10 s · 9 s“.
    static func best(_ progress: SkillStageProgress) -> String? {
        guard !progress.bestValues.isEmpty else { return nil }
        return progress.bestValues.map { value($0, metric: progress.stage.goal.metric) }.joined(separator: " · ")
    }

    static func state(_ state: SkillStageState) -> String {
        switch state {
        case .achieved(let date?): String(localized: "Geschafft am \(GravityFormat.day(date))")
        case .achieved(nil): String(localized: "Geschafft")
        case .current: String(localized: "Aktuelle Stufe")
        case .locked: String(localized: "Noch gesperrt")
        }
    }

    static func symbol(_ category: SkillCategory) -> String {
        switch category {
        case .pull: "arrow.down.to.line"
        case .push: "arrow.up.to.line"
        case .core: "circle.grid.cross"
        case .legs: "figure.step.training"
        }
    }
}

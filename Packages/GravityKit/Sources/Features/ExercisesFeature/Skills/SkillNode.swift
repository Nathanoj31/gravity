import DesignSystem
import ProgressionEngine
import SwiftUI

/// Eine Stufe als Stern im Skill-Baum: erreicht = leuchtend gefüllt, aktuell = Ring mit Fortschritt,
/// gesperrt = blasse Kontur (CA-05).
struct SkillNode: View {
    let state: SkillStageState
    var progress: Double = 0
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            switch state {
            case .achieved:
                Circle()
                    .fill(GravityColor.accent)
                    .shadow(color: GravityColor.accent.opacity(0.7), radius: size / 4)
                Image(systemName: "star.fill")
                    .font(.gravity(size: size * 0.42, weight: .bold))
                    .foregroundStyle(.white)
            case .current:
                Circle()
                    .fill(GravityColor.background)
                Circle()
                    .stroke(GravityColor.muted, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: max(progress, 0.02))
                    .stroke(GravityColor.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Circle()
                    .fill(GravityColor.textPrimary)
                    .frame(width: size * 0.25, height: size * 0.25)
            case .locked:
                Circle()
                    .fill(GravityColor.background)
                Circle()
                    .stroke(GravityColor.hairline, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Die Stufen eines Skills als Sternbild: Knoten, verbunden durch Linien. Erreichte Strecken leuchten.
struct SkillConstellation: View {
    let progress: SkillProgress
    var nodeSize: CGFloat = 30

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(progress.stages.enumerated()), id: \.offset) { index, stage in
                if index > 0 {
                    Rectangle()
                        .fill(stage.state.isAchieved ? GravityColor.accent.opacity(0.8) : GravityColor.hairline)
                        .frame(height: 2)
                        .frame(minWidth: 8)
                }
                SkillNode(state: stage.state, progress: stage.progress, size: nodeSize)
            }
        }
    }
}

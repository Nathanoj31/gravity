import DesignSystem
import SwiftUI

/// Technik-Hinweise einer mitgelieferten Übung als nummerierte Merksätze (`ExerciseGuide`).
struct ExerciseGuidePanel: View {
    let cues: [String]

    var body: some View {
        GravityPanel("Technik") {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                ForEach(Array(cues.enumerated()), id: \.offset) { index, cue in
                    HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.small) {
                        Text("\(index + 1)")
                            .font(.gravity(.footnote, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.accent)
                            .frame(width: 16, alignment: .leading)
                        Text(cue)
                            .font(.gravity(.subheadline))
                            .foregroundStyle(GravityColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(GravitySpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

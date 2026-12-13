import Analytics
import DesignSystem
import Domain
import Persistence
import RecoveryEngine
import SwiftUI

/// Regenerations-Vorschau im Körper-Tab (BO-03): die drei am wenigsten erholten Muskeln,
/// sortiert vom niedrigsten Wert an, daneben der Körper von der Seite, auf der der erste liegt.
struct RecoveryPreviewPanel: View {
    let workouts: [Workout]

    private static let shownMuscles = 3

    var body: some View {
        let status = RecoveryModel().status(stimuli: MuscleStatus.stimuli(from: workouts), now: .now)
        let strained = Self.leastRecovered(status)
        GravityPanel("Regeneration") {
            NavigationLink(value: BodyRoute.muscles(.recovery)) {
                HStack(spacing: GravitySpacing.medium) {
                    MuscleBodyView(facing: strained.first?.visibleSide ?? .front, isInteractive: false) {
                        GravityColor.bodyModelRecovery(percent: status[$0]?.percent ?? 100)
                    }
                    .frame(width: 80, height: 150)

                    VStack(alignment: .leading, spacing: GravitySpacing.small) {
                        if strained.isEmpty {
                            Text("Alle Muskeln erholt")
                                .font(.gravity(.subheadline, weight: .semibold))
                            Text("Bereit für jedes Training")
                                .font(.gravity(.caption))
                                .foregroundStyle(GravityColor.textSecondary)
                        } else {
                            Text("Am wenigsten erholt")
                                .font(.gravity(.caption, weight: .semibold))
                                .foregroundStyle(GravityColor.textTertiary)
                            ForEach(strained, id: \.self) { muscle in
                                row(muscle, percent: status[muscle]?.percent ?? 100)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "chevron.right")
                        .font(.gravity(.footnote, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            NavigationLink(value: BodyRoute.muscles(.load)) {
                HStack {
                    PanelRow("Belastung pro Muskel", value: "", systemImage: "flame.fill", color: GravityColor.Data.strength)
                    Image(systemName: "chevron.right")
                        .font(.gravity(.footnote, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private func row(_ muscle: MuscleGroup, percent: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(muscle.displayName)
                    .font(.gravity(.footnote, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Text("\(Int(percent.rounded())) %")
                    .font(.gravity(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
            MiniProgressBar(fraction: percent / 100, color: GravityColor.recovery(percent: percent), height: 4)
        }
        .accessibilityElement(children: .combine)
    }

    /// Nicht voll erholte Muskeln, der am wenigsten erholte zuerst.
    static func leastRecovered(_ status: [MuscleGroup: RecoveryStatus]) -> [MuscleGroup] {
        Array(
            MuscleGroup.allCases
                .filter { (status[$0]?.percent ?? 100) < 100 }
                .sorted { (status[$0]?.percent ?? 100) < (status[$1]?.percent ?? 100) }
                .prefix(shownMuscles)
        )
    }
}

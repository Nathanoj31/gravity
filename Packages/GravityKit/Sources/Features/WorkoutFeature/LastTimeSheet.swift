import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Sätze der letzten Ausführung auf demselben Gerät, als ruhiges Panel.
struct LastTimeSheet: View {
    let name: String
    let kind: ExerciseKind
    let performance: LastPerformance

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                    if performance.groups.isEmpty {
                        PanelEmptyState(
                            "Noch kein letztes Mal",
                            message: String(localized: "Sobald du \(name) einmal trainiert hast, stehen die Werte hier."),
                            systemImage: "clock"
                        )
                    } else {
                        if let date = performance.date {
                            Text(date.formatted(date: .complete, time: .omitted))
                                .font(.gravity(.headline))
                                .foregroundStyle(GravityColor.textSecondary)
                        }
                        GravityPanel {
                            ForEach(Array(performance.groups.enumerated()), id: \.offset) { index, sides in
                                row(number: index + 1, sides: sides)
                            }
                        }
                    }
                }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.vertical, GravitySpacing.medium)
            }
            .background(GravityColor.background)
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .gravitySheet()
    }

    private func row(number: Int, sides: [SetSide: SetValues]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.small) {
            Text("\(number)")
                .font(.gravity(.subheadline, weight: .bold).monospacedDigit())
                .foregroundStyle(GravityColor.textSecondary)
                .frame(width: 24, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(SetSide.allCases.filter { sides[$0] != nil }, id: \.self) { side in
                    let values = sides[side] ?? SetValues()
                    let prefix = side == .both ? "" : "\(side == .left ? "L" : "R")  "
                    Text(prefix + SetValuesFormat.describe(values, kind: kind))
                        .font(.gravity(.body, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                }
            }
            Spacer()
        }
    }
}

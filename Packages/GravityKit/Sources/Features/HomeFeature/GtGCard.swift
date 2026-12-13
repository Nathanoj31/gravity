import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Karte „GtG heute“ auf Home (Variante D „Großer Zähler“): große Zahl 3/5, Wdh.-Summe, Balken je Satz,
/// rechts −1 zum Korrigieren und „+1“ als einzige rote Aktion. Ein Tipp auf die Karte öffnet die Übung.
struct GtGCard: View {
    let settings: GtGSettings
    let progress: GtGProgress
    let onAction: @MainActor (HomeAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            header
            HStack(alignment: .lastTextBaseline, spacing: GravitySpacing.small) {
                count
                Text(detail)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                buttons
                    .alignmentGuide(.lastTextBaseline) { $0[.bottom] - 6 }
            }
            GtGSegmentBar(done: progress.done, target: progress.target, color: tint)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .animation(.snappy, value: progress.done)
        .sensoryFeedback(.increase, trigger: progress.done)
    }

    private var header: some View {
        Button {
            if let id = settings.exerciseID { onAction(.openExercise(id)) }
        } label: {
            HStack {
                Text("GtG heute")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer()
                if progress.isComplete {
                    Text("Geschafft")
                        .font(.gravity(.footnote, weight: .semibold))
                        .foregroundStyle(GravityColor.Status.success)
                }
                if settings.exerciseID != nil {
                    Image(systemName: "chevron.right")
                        .font(.gravity(.footnote, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var count: some View {
        let done = Text("\(progress.done)")
            .foregroundStyle(progress.isComplete ? GravityColor.Status.success : GravityColor.textPrimary)
        let target = Text("/\(progress.target)").font(.gravity(.title2, weight: .semibold)).foregroundStyle(GravityColor.textTertiary)
        return Text("\(done)\(target)")
            .font(.gravity(size: 34, weight: .bold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .accessibilityLabel(Text("\(progress.done) von \(progress.target) Sätzen"))
    }

    private var buttons: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            if progress.done > 0 {
                Button {
                    onAction(.undoGtGSet)
                } label: {
                    Image(systemName: "minus")
                        .font(.gravity(.body, weight: .bold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .frame(width: 40, height: 40)
                        .outlineBackground(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Letzten Satz zurücknehmen"))
            }
            Button {
                onAction(.logGtGSet)
            } label: {
                Text("+1")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                    .frame(width: 64, height: 40)
                    .background(progress.isComplete ? Color.clear : GravityColor.Action.primary, in: .capsule)
                    .outlineBackground(.capsule, color: progress.isComplete ? GravityColor.outline : .clear)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Einen Satz \(settings.exerciseName) zählen"))
        }
    }

    /// „Klimmzüge · 15/25 Wdh.“
    private var detail: String {
        "\(settings.exerciseName) · \(progress.totalReps)/\(progress.target * settings.repsPerSet) " + String(localized: "Wdh.")
    }

    private var tint: Color {
        progress.isComplete ? GravityColor.Status.success : GravityColor.Data.strength
    }
}

/// Ein Balkenstück je Satz des Tagesziels; erledigte in Farbe.
struct GtGSegmentBar: View {
    let done: Int
    let target: Int
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(target, 1), id: \.self) { index in
                Capsule()
                    .fill(index < done ? color : GravityColor.surfaceElevated)
                    .frame(height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

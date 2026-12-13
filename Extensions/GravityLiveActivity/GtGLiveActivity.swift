import ActivityKit
import LiveActivityService
import SwiftUI
import WidgetKit

/// GtG-Live-Activity (Variante D „Großer Zähler“): erscheint nur kurz nach einem „+1“ und nur mit Schalter in den
/// GtG-Einstellungen (`GtGActivityController`). Sperrbildschirm: Kopfzeile mit Übung und Wdh.-Summe, groß „3/5“, darunter −1 und „+1 Satz“.
/// Dynamic Island: „GtG“ links, „3/5“ rechts. Bewusst ohne leuchtenden Rand.
struct GtGLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GtGActivityAttributes.self) { context in
            GtGLockScreenView(state: context.state)
                .activityBackgroundTint(ActivityColor.background)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("GtG · \(context.state.exerciseName)")
                        .font(.widget(.subheadline, weight: .semibold))
                        .foregroundStyle(ActivityColor.secondary)
                        .lineLimit(1)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    GtGCountText(state: context.state, size: 26)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        GtGSegments(state: context.state)
                        GtGActivityButtons(state: context.state, height: 38)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Text("GtG")
                    .font(.widget(.subheadline, weight: .bold))
                    .foregroundStyle(.white)
            } compactTrailing: {
                Text(verbatim: "\(context.state.done)/\(context.state.target)")
                    .font(.widget(.subheadline, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(GtGWidgetColor.tint(context.state))
            } minimal: {
                Text(verbatim: "\(context.state.done)")
                    .font(.widget(.subheadline, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(GtGWidgetColor.tint(context.state))
            }
            .keylineTint(GtGWidgetColor.progress)
        }
    }
}

private struct GtGLockScreenView: View {
    let state: GtGDayState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("GtG · \(state.exerciseName)")
                    .font(.widget(.subheadline, weight: .semibold))
                    .foregroundStyle(ActivityColor.secondary)
                    .lineLimit(1)
                Spacer()
                Text(state.isComplete ? "Geschafft" : "\(state.totalReps) von \(state.targetReps) Wdh.")
                    .font(.widget(.caption, weight: state.isComplete ? .semibold : .regular))
                    .foregroundStyle(state.isComplete ? WidgetColor.success : ActivityColor.tertiary)
            }
            GtGCountText(state: state, size: 38)
            if !state.isComplete {
                GtGActivityButtons(state: state, height: 40)
            }
        }
        // Der Sperrbildschirm gibt keinen eigenen Innenabstand vor: wie bei Apples Live Activities rundum 16 pt,
        // damit Text und Knöpfe nicht am abgerundeten Rand kleben.
        .padding(16)
        .background { WidgetBackdrop(inset: 8) }
    }
}

/// −1 (nur mit Satz) und „+1 Satz“ über die volle Breite.
private struct GtGActivityButtons: View {
    let state: GtGDayState
    let height: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            if state.done > 0 {
                Button(intent: UndoGtGSetIntent()) {
                    Text(verbatim: "−1")
                        .font(.widget(.subheadline, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: height)
                        .widgetButtonBackground(isProminent: false, in: .capsule)
                }
                .buttonStyle(.plain)
            }
            GtGPlusButton(state: state, title: String(localized: "+1 Satz"), height: height)
        }
    }
}

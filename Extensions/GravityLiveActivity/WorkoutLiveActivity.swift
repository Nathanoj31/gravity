import ActivityKit
import AppIntents
import LiveActivityService
import SwiftUI
import WidgetKit

/// Farben wie im DesignSystem; die Extension bindet das DesignSystem bewusst nicht ein, damit sie klein bleibt.
private enum ActivityColor {
    static let accent = Color(red: 1, green: 48 / 255, blue: 48 / 255)
    static let secondary = Color.white.opacity(0.62)
    static let background = Color(red: 17 / 255, green: 17 / 255, blue: 19 / 255)
}

/// Live Activity auf dem Sperrbildschirm und in der Dynamic Island (SY-01, SY-02).
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(ActivityColor.background)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(context.state.exerciseName).lineLimit(1)
                    } icon: {
                        Image(systemName: "dumbbell.fill").foregroundStyle(ActivityColor.accent)
                    }
                    .font(.subheadline.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let locker = context.state.lockerNumber {
                        Label(locker, systemImage: "lock.fill")
                            .font(.subheadline)
                            .foregroundStyle(ActivityColor.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        SetLine(state: context.state)
                        ActionButtons(state: context.state)
                    }
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill").foregroundStyle(ActivityColor.accent)
            } compactTrailing: {
                CompactStatus(state: context.state)
            } minimal: {
                if let rest = context.state.restInterval() {
                    ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .progressViewStyle(.circular)
                        .tint(ActivityColor.accent)
                } else {
                    Image(systemName: "dumbbell.fill").foregroundStyle(ActivityColor.accent)
                }
            }
            .keylineTint(ActivityColor.accent)
        }
    }
}

private struct LockScreenView: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(state.exerciseName)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                if let locker = state.lockerNumber {
                    Label(locker, systemImage: "lock.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ActivityColor.secondary)
                }
            }
            SetLine(state: state)
            ActionButtons(state: state)
        }
        .foregroundStyle(.white)
        .padding(16)
    }
}

/// „Satz 2 von 4 · 80 kg × 8“ und, während der Pause, der Countdown.
private struct SetLine: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.setLabel).font(.subheadline.weight(.semibold))
                if let next = state.nextSet {
                    Text(next).font(.subheadline).foregroundStyle(ActivityColor.secondary)
                }
            }
            Spacer()
            if let rest = state.restInterval() {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Pause").font(.caption).foregroundStyle(ActivityColor.secondary)
                    Text(timerInterval: rest, countsDown: true)
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(ActivityColor.accent)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 90, alignment: .trailing)
                }
            }
        }
    }
}

/// Buttons laufen als App Intents im Prozess der App (SY-02).
private struct ActionButtons: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            Button(intent: CompleteSetIntent()) {
                Label("Satz erledigt", systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .tint(ActivityColor.accent)
            if state.restInterval() != nil {
                Button(intent: SkipRestIntent()) {
                    Label("Pause überspringen", systemImage: "forward.end.fill")
                        .frame(maxWidth: .infinity)
                }
                .tint(.white.opacity(0.25))
            }
        }
        .buttonStyle(.borderedProminent)
        .font(.subheadline.weight(.semibold))
    }
}

/// Kompakt: Pausen-Countdown, sonst die erledigten Sätze.
private struct CompactStatus: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        if let rest = state.restInterval() {
            Text(timerInterval: rest, countsDown: true)
                .monospacedDigit()
                .foregroundStyle(ActivityColor.accent)
                .frame(maxWidth: 52)
        } else {
            Text("\(state.completedSets)")
                .monospacedDigit()
                .foregroundStyle(ActivityColor.accent)
        }
    }
}

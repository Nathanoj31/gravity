import ActivityKit
import AppIntents
import LiveActivityService
import SwiftUI
import WidgetKit

/// Farben wie im DesignSystem; die Extension bindet das DesignSystem bewusst nicht ein, damit sie klein bleibt.
enum ActivityColor {
    static let accent = Color(red: 1, green: 48 / 255, blue: 48 / 255)
    static let heart = Color(red: 1, green: 55 / 255, blue: 95 / 255)
    static let secondary = Color.white.opacity(0.62)
    static let tertiary = Color.white.opacity(0.38)
    static let muted = Color.white.opacity(0.18)
    static let button = Color.white.opacity(0.14)
    static let background = Color(red: 31 / 255, green: 32 / 255, blue: 36 / 255)
}

/// Live Activity auf dem Sperrbildschirm und in der Dynamic Island (SY-01, SY-02).
///
/// Sperrbildschirm: Kopfzeile mit Training, Puls und Dauer, darunter groß die Übung bzw. die Pause,
/// Satz-Fortschritt, die nächste Übung und Knöpfe. Bewusst ohne leuchtenden Rand.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(ActivityColor.background)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ExpandedLeading(state: context.state)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ExpandedTrailing(attributes: context.attributes, state: context.state)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ExpandedBottom(state: context.state)
                }
            } compactLeading: {
                CompactLeading(state: context.state)
            } compactTrailing: {
                CompactTrailing(attributes: context.attributes, state: context.state)
            } minimal: {
                MinimalView(state: context.state)
            }
            .keylineTint(ActivityColor.accent)
        }
    }
}

// MARK: - Sperrbildschirm

private struct LockScreenView: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TopRow(attributes: attributes, state: state)
            HStack(alignment: .center, spacing: 12) {
                MainStatus(state: state)
                Spacer(minLength: 4)
                ActionButtons(state: state)
            }
            ProgressRow(state: state)
            if let next = state.nextExerciseName {
                NextExerciseLine(name: next, values: state.nextExerciseSet)
            }
        }
        .foregroundStyle(.white)
        .padding(14)
    }
}

/// Training, Spind, Puls und Dauer in einer ruhigen Kopfzeile.
private struct TopRow: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "dumbbell.fill")
                .foregroundStyle(ActivityColor.accent)
            Text(attributes.workoutTitle)
                .lineLimit(1)
            if let locker = state.lockerNumber {
                Label(locker, systemImage: "lock.fill")
                    .labelStyle(CompactLabelStyle())
                    .foregroundStyle(ActivityColor.tertiary)
                    .fixedSize()
            }
            Spacer(minLength: 4)
            if let heartRate = state.heartRate {
                HeartRateLabel(value: heartRate)
            }
            Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(width: 64, alignment: .trailing)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(ActivityColor.secondary)
    }
}

/// Übung mit Satz und Werten, während der Pause stattdessen der große Countdown.
private struct MainStatus: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        if let rest = state.restInterval() {
            VStack(alignment: .leading, spacing: 0) {
                Text("Pause · danach \(state.setLabel)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ActivityColor.secondary)
                    .lineLimit(1)
                Text(timerInterval: rest, countsDown: true)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(ActivityColor.accent)
                    .lineLimit(1)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.exerciseName)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(setDetail)
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(ActivityColor.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var setDetail: String {
        guard let values = state.nextSet else { return state.setLabel }
        return "\(state.setLabel) · \(values)"
    }
}

/// Während der Pause der ablaufende Balken, sonst ein Segment pro Satz der aktuellen Übung.
private struct ProgressRow: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        if let rest = state.restInterval() {
            ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.linear)
                .tint(ActivityColor.accent)
        } else if state.exerciseSetsTotal > 0 {
            HStack(spacing: 4) {
                ForEach(0..<min(state.exerciseSetsTotal, 12), id: \.self) { index in
                    Capsule()
                        .fill(index < state.exerciseSetsDone ? ActivityColor.accent : ActivityColor.muted)
                        .frame(height: 6)
                }
            }
        }
    }
}

/// „Danach: Rudern · 60 kg × 10“.
private struct NextExerciseLine: View {
    let name: String
    let values: String?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.turn.down.right")
                .foregroundStyle(ActivityColor.tertiary)
            Text("Danach")
                .foregroundStyle(ActivityColor.tertiary)
            Text(name)
                .foregroundStyle(ActivityColor.secondary)
                .lineLimit(1)
            if let values {
                Text(values)
                    .foregroundStyle(ActivityColor.tertiary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .font(.footnote.weight(.medium))
    }
}

/// Buttons laufen als App Intents im Prozess der App (SY-02).
/// Ohne Pause: Satz abhaken. In der Pause: +15 s und Überspringen.
private struct ActionButtons: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            if state.restInterval() != nil {
                Button(intent: ExtendRestIntent()) {
                    Text("+15")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .frame(width: 46, height: 46)
                        .background(ActivityColor.button, in: .circle)
                }
                .accessibilityLabel("Pause um 15 Sekunden verlängern")
                Button(intent: SkipRestIntent()) {
                    Image(systemName: "forward.end.fill")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(width: 60, height: 46)
                        .background(.white, in: .capsule)
                }
                .accessibilityLabel("Pause überspringen")
            } else if state.exerciseSetsDone < state.exerciseSetsTotal {
                // Wdh. anpassen, bevor der Satz abgehakt wird, ohne das iPhone zu entsperren.
                if state.nextSet != nil {
                    Button(intent: AdjustRepsIntent(delta: -1)) {
                        Text("−1")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .frame(width: 40, height: 46)
                            .background(ActivityColor.button, in: .circle)
                    }
                    .accessibilityLabel("Eine Wiederholung weniger")
                    Button(intent: AdjustRepsIntent(delta: 1)) {
                        Text("+1")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .frame(width: 40, height: 46)
                            .background(ActivityColor.button, in: .circle)
                    }
                    .accessibilityLabel("Eine Wiederholung mehr")
                }
                Button(intent: CompleteSetIntent()) {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.black)
                        .frame(width: 60, height: 46)
                        .background(.white, in: .capsule)
                }
                .accessibilityLabel("Satz erledigt")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}

private struct HeartRateLabel: View {
    let value: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "heart.fill")
                .foregroundStyle(ActivityColor.heart)
            Text("\(value)")
                .monospacedDigit()
            // Einheit dazu, damit die Zahl allein nicht rätselhaft ist.
            Text("bpm")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityLabel(Text("Puls \(value) Schläge pro Minute"))
    }
}

/// Symbol direkt vor dem Text, ohne den großen Standardabstand.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.font(.caption2)
            configuration.title
        }
    }
}

// MARK: - Dynamic Island

private struct ExpandedLeading: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.restInterval() == nil ? state.exerciseName : String(localized: "Pause"))
                .font(.headline)
                .lineLimit(1)
            Text(state.restInterval() == nil ? state.setLabel : String(localized: "Danach: \(state.exerciseName)"))
                .font(.caption.weight(.medium))
                .foregroundStyle(ActivityColor.secondary)
                .lineLimit(1)
        }
        .padding(.leading, 4)
        .padding(.top, 4)
    }
}

private struct ExpandedTrailing: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            if let rest = state.restInterval() {
                Text(timerInterval: rest, countsDown: true)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ActivityColor.accent)
            } else {
                Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
            }
            if let heartRate = state.heartRate {
                HeartRateLabel(value: heartRate)
                    .font(.caption.weight(.semibold))
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: 96, alignment: .trailing)
        .padding(.trailing, 4)
        .padding(.top, 4)
    }
}

private struct ExpandedBottom: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProgressRow(state: state)
            HStack(alignment: .center) {
                if state.restInterval() == nil, let values = state.nextSet {
                    Text(values)
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                } else if let next = state.nextExerciseName {
                    NextExerciseLine(name: next, values: state.nextExerciseSet)
                } else {
                    Text(state.setLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ActivityColor.secondary)
                }
                Spacer(minLength: 4)
                ActionButtons(state: state)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Kompakt links: Pausen-Ring bzw. Hantel.
private struct CompactLeading: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        if let rest = state.restInterval() {
            ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.circular)
                .tint(ActivityColor.accent)
                .frame(width: 20, height: 20)
        } else {
            Image(systemName: "dumbbell.fill")
                .foregroundStyle(ActivityColor.accent)
        }
    }
}

/// Kompakt rechts: Pausen-Countdown in Akzentfarbe, sonst die Trainingsdauer.
private struct CompactTrailing: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        Group {
            if let rest = state.restInterval() {
                Text(timerInterval: rest, countsDown: true)
                    .foregroundStyle(ActivityColor.accent)
            } else {
                Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                    .foregroundStyle(.white)
            }
        }
        .font(.system(.subheadline, design: .rounded).weight(.semibold))
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .frame(width: 50, alignment: .trailing)
    }
}

private struct MinimalView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        if let rest = state.restInterval() {
            ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.circular)
                .tint(ActivityColor.accent)
        } else {
            Image(systemName: "dumbbell.fill").foregroundStyle(ActivityColor.accent)
        }
    }
}

// MARK: - Vorschau

private extension WorkoutActivityAttributes {
    static var preview: Self {
        WorkoutActivityAttributes(workoutTitle: "Push", startedAt: .now.addingTimeInterval(-1_520))
    }
}

private extension WorkoutActivityAttributes.ContentState {
    static var working: Self {
        Self(
            exerciseName: "Bankdrücken",
            setLabel: "Satz 2 von 4",
            nextSet: "80 kg × 8",
            completedSets: 5,
            totalSets: 16,
            exerciseSetsDone: 1,
            exerciseSetsTotal: 4,
            nextExerciseName: "Schrägbank KH",
            nextExerciseSet: "28 kg × 10",
            heartRate: 124,
            lockerNumber: "225"
        )
    }

    static var resting: Self {
        var state = working
        state.restStartedAt = .now
        state.restEndsAt = .now.addingTimeInterval(90)
        return state
    }
}

#Preview("Sperrbildschirm", as: .content, using: WorkoutActivityAttributes.preview) {
    WorkoutLiveActivity()
} contentStates: {
    WorkoutActivityAttributes.ContentState.working
    WorkoutActivityAttributes.ContentState.resting
}

#Preview("Dynamic Island", as: .dynamicIsland(.expanded), using: WorkoutActivityAttributes.preview) {
    WorkoutLiveActivity()
} contentStates: {
    WorkoutActivityAttributes.ContentState.working
    WorkoutActivityAttributes.ContentState.resting
}

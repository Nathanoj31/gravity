import ActivityKit
import AppIntents
import LiveActivityService
import SwiftUI
import WidgetKit

/// Live Activity auf dem Sperrbildschirm und in der Dynamic Island (SY-01, SY-02).
///
/// Sperrbildschirm: Kopfzeile mit Übung, Puls und Dauer, darunter groß die Werte des nächsten Satzes
/// bzw. der Pausen-Countdown, darunter eine eigene Knopfzeile über die volle Breite. So wird nichts
/// abgeschnitten, auch nicht bei langen Werten. Bewusst ohne leuchtenden Rand.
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
            MainStatus(state: state)
            if state.hasActions {
                ActionButtons(state: state)
            }
            ProgressRow(state: state)
        }
        .foregroundStyle(.white)
        .padding(14)
        .background { WidgetBackdrop(inset: 8) }
    }
}

/// Übung, Spind, Puls und Dauer in einer Kopfzeile.
private struct TopRow: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "dumbbell.fill")
                .foregroundStyle(ActivityColor.accent)
            Text(state.exerciseName)
                .foregroundStyle(.white)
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
                    .fixedSize()
            }
            if let energy = state.activeEnergy {
                EnergyLabel(value: energy)
                    .fixedSize()
            }
            Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(width: 64, alignment: .trailing)
        }
        .font(.widget(.subheadline, weight: .semibold))
        .foregroundStyle(ActivityColor.secondary)
    }
}

/// Groß die Werte des nächsten Satzes, rechts daneben der Satz. In der Pause der Countdown, rechts was danach kommt.
private struct MainStatus: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 12) {
            if let rest = state.restInterval() {
                Text(timerInterval: rest, countsDown: true)
                    .font(.widget(size: 34, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(ActivityColor.accent)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 1) {
                    Text("Danach \(state.setLabel)")
                        .font(.widget(.caption, weight: .semibold))
                        .foregroundStyle(ActivityColor.tertiary)
                    if let values = state.nextSet {
                        Text(values)
                            .font(.widget(.subheadline, weight: .semibold))
                            .foregroundStyle(ActivityColor.secondary)
                    }
                }
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
            } else {
                SetValuesText(state: state, size: 34)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if state.nextSet != nil {
                    Text(state.setLabel)
                        .font(.widget(.subheadline, weight: .semibold))
                        .foregroundStyle(ActivityColor.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
    }
}

/// „80 kg × 8“ groß und gut lesbar; ohne Werte steht dort der Satz („Satz 2 von 4“).
private struct SetValuesText: View {
    let state: WorkoutActivityAttributes.ContentState
    let size: CGFloat

    var body: some View {
        Text(state.nextSet ?? state.setLabel)
            .font(.widget(size: state.nextSet == nil ? size * 0.7 : size, weight: .bold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText())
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
                        .frame(height: 5)
                }
            }
        }
    }
}

/// Eigene Knopfzeile über die volle Breite, damit die Werte darüber nie abgeschnitten werden.
/// Ohne Pause: −1, +1 und breit „Erledigt“. In der Pause: +15 s und breit „Überspringen“.
/// Die Knöpfe laufen als App Intents im Prozess der App (SY-02).
private struct ActionButtons: View {
    let state: WorkoutActivityAttributes.ContentState
    var height: CGFloat = 44

    var body: some View {
        HStack(spacing: 8) {
            if state.restInterval() != nil {
                Button(intent: ExtendRestIntent()) {
                    Text("+15 s")
                        .font(.widget(.subheadline, weight: .bold).monospacedDigit())
                        .frame(width: 76, height: height)
                        .widgetButtonBackground(isProminent: false, in: .capsule)
                }
                .accessibilityLabel("Pause um 15 Sekunden verlängern")
                Button(intent: SkipRestIntent()) {
                    Label("Überspringen", systemImage: "forward.end.fill")
                        .font(.widget(.subheadline, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background(.white, in: .capsule)
                }
                .accessibilityLabel("Pause überspringen")
            } else if state.hasOpenSet {
                // Wdh. anpassen, bevor der Satz abgehakt wird, ohne das iPhone zu entsperren.
                if state.nextSet != nil {
                    Button(intent: AdjustRepsIntent(delta: -1)) {
                        Text("−1")
                            .font(.widget(.headline, weight: .bold).monospacedDigit())
                            .frame(width: 64, height: height)
                            .widgetButtonBackground(isProminent: false, in: .capsule)
                    }
                    .accessibilityLabel("Eine Wiederholung weniger")
                    Button(intent: AdjustRepsIntent(delta: 1)) {
                        Text("+1")
                            .font(.widget(.headline, weight: .bold).monospacedDigit())
                            .frame(width: 64, height: height)
                            .widgetButtonBackground(isProminent: false, in: .capsule)
                    }
                    .accessibilityLabel("Eine Wiederholung mehr")
                }
                Button(intent: CompleteSetIntent()) {
                    Label("Erledigt", systemImage: "checkmark")
                        .font(.widget(.subheadline, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background(.white, in: .capsule)
                }
                .accessibilityLabel("Satz erledigt")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}

private extension WorkoutActivityAttributes.ContentState {
    var hasOpenSet: Bool { exerciseSetsDone < exerciseSetsTotal }

    /// Ob die Knopfzeile etwas zu zeigen hat.
    var hasActions: Bool { restInterval() != nil || hasOpenSet }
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
                .font(.widget(.caption2, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityLabel(Text("Puls \(value) Schläge pro Minute"))
    }
}

/// Aktive kcal seit Trainingsbeginn, von der Apple Watch (Ideenliste 15.12., 9C).
private struct EnergyLabel: View {
    let value: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill")
                .foregroundStyle(ActivityColor.energy)
            Text("\(value)")
                .monospacedDigit()
            Text("kcal")
                .font(.widget(.caption2, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityLabel(Text("\(value) Kilokalorien"))
    }
}

/// Symbol direkt vor dem Text, ohne den großen Standardabstand.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.font(.widget(.caption2))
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
                .font(.widget(.headline))
                .lineLimit(1)
            Text(state.restInterval() == nil ? state.setLabel : String(localized: "Danach: \(state.exerciseName)"))
                .monospacedDigit()
                .font(.widget(.caption, weight: .medium))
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
                    .font(.widget(.title2, weight: .bold))
                    .foregroundStyle(ActivityColor.accent)
            } else {
                Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                    .font(.widget(.title3, weight: .semibold))
            }
            if let heartRate = state.heartRate {
                HeartRateLabel(value: heartRate)
                    .font(.widget(.caption, weight: .semibold))
            }
            if let energy = state.activeEnergy {
                EnergyLabel(value: energy)
                    .font(.widget(.caption, weight: .semibold))
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: 96, alignment: .trailing)
        .padding(.trailing, 4)
        .padding(.top, 4)
    }
}

/// Unten in der aufgeklappten Insel: groß die Werte bzw. was nach der Pause kommt, darunter die Knöpfe in eigener Zeile.
private struct ExpandedBottom: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if state.restInterval() == nil {
                SetValuesText(state: state, size: 28)
            } else if let values = state.nextSet {
                Text(values)
                    .font(.widget(.headline))
                    .monospacedDigit()
                    .foregroundStyle(ActivityColor.secondary)
                    .lineLimit(1)
            }
            if state.hasActions {
                ActionButtons(state: state, height: 40)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Kompakt links: was als Nächstes kommt, kurz als „80×8“ (Variante 16A). Ohne Werte die Hantel.
private struct CompactLeading: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        if let values = CompactValues.make(state.nextSet ?? state.nextExerciseSet) {
            Text(values)
                .font(.widget(.subheadline, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: 64, alignment: .leading)
        } else {
            Image(systemName: "dumbbell.fill")
                .foregroundStyle(ActivityColor.accent)
        }
    }
}

/// Kompakt rechts: in der Pause der Countdown in Akzentfarbe, sonst der Satz der Übung („2/3“).
private struct CompactTrailing: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        Group {
            if let rest = state.restInterval() {
                Text(timerInterval: rest, countsDown: true)
                    .foregroundStyle(ActivityColor.accent)
            } else if state.exerciseSetsTotal > 0 {
                Text(verbatim: "\(min(state.exerciseSetsDone + 1, state.exerciseSetsTotal))/\(state.exerciseSetsTotal)")
                    .foregroundStyle(.white)
            } else {
                Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                    .foregroundStyle(.white)
            }
        }
        .font(.widget(.subheadline, weight: .semibold))
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .frame(width: 50, alignment: .trailing)
    }
}

/// Kurzform der Satzwerte für die kleine Insel: „80 kg × 8“ → „80×8“.
enum CompactValues {
    static func make(_ values: String?) -> String? {
        guard let values, !values.isEmpty else { return nil }
        let units = [" kg", " lbs", " lb", " Wdh.", " s"]
        var result = values
        for unit in units {
            result = result.replacingOccurrences(of: unit, with: "")
        }
        return result.replacingOccurrences(of: " × ", with: "×")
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
            activeEnergy: 215,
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

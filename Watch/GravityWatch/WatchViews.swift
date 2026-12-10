import SwiftUI
import WatchLink

/// Farben wie in der iPhone-App; die Watch bindet das DesignSystem nicht ein, damit sie klein bleibt.
enum WatchColor {
    static let accent = Color(red: 1, green: 48 / 255, blue: 48 / 255)
    static let success = Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255)
    static let heart = Color(red: 1, green: 55 / 255, blue: 95 / 255)
    static let tile = Color.white.opacity(0.12)
    /// `GravityColor.Data.strength` für GtG.
    static let strength = Color(red: 234 / 255, green: 121 / 255, blue: 77 / 255)
}

/// Wählt die passende Ansicht: kein Training, Pause, aktueller Satz oder fertig.
struct WatchRootView: View {
    let model: WatchWorkoutModel

    var body: some View {
        NavigationStack {
            Group {
                if !model.state.isActive, let gtg = model.gtg, gtg.isEnabled {
                    GtGWatchView(model: model, gtg: gtg)
                } else if !model.state.isActive {
                    IdleView(heartRate: model.heartRate)
                } else if let rest = model.state.restInterval() {
                    RestView(model: model, interval: rest)
                } else if model.current != nil {
                    SetView(model: model)
                } else {
                    DoneView()
                }
            }
            .animation(.snappy, value: model.state)
        }
        .tint(WatchColor.accent)
    }
}

/// Aktueller Satz: Übung, Gewicht und Wdh. groß, Digital Crown ändert den gewählten Wert, Haken unten (WA-02, WA-03).
private struct SetView: View {
    let model: WatchWorkoutModel
    @State private var crown = 0.0

    var body: some View {
        if let current = model.current {
            VStack(spacing: 6) {
                VStack(spacing: 0) {
                    Text(current.exerciseName)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: 6) {
                        Text(current.label)
                            .foregroundStyle(.secondary)
                        if let heartRate = model.heartRate {
                            HeartRateLabel(value: heartRate)
                        }
                    }
                    .font(.footnote)
                }
                HStack(spacing: 6) {
                    if current.hasLoad {
                        ValueTile(
                            value: current.loadPrefix + model.formattedLoad(),
                            unit: model.state.weightUnit,
                            isFocused: model.focus == .load
                        ) { model.focus = .load }
                    }
                    ValueTile(
                        value: model.reps.map(String.init) ?? "–",
                        unit: String(localized: "Wdh."),
                        isFocused: model.focus == .reps || !current.hasLoad
                    ) { model.focus = .reps }
                }
                Button {
                    model.complete()
                } label: {
                    Label("Erledigt", systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .tint(WatchColor.success)
                .buttonStyle(.borderedProminent)
            }
            .focusable()
            .digitalCrownRotation(
                $crown,
                from: -10_000,
                through: 10_000,
                by: 1,
                sensitivity: .low,
                isContinuous: true,
                isHapticFeedbackEnabled: true
            )
            .onChange(of: crown) { old, new in
                model.step(Int(new.rounded()) - Int(old.rounded()))
            }
            .sensoryFeedback(.success, trigger: model.completedCount)
            .navigationTitle(model.state.title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Wert-Kachel; die gewählte hat einen Rahmen in der Akzentfarbe und hört auf die Digital Crown.
private struct ValueTile: View {
    let value: String
    let unit: String
    let isFocused: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 0) {
                Text(value)
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(WatchColor.tile, in: .rect(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isFocused ? WatchColor.accent : .clear, lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isFocused ? .isSelected : [])
    }
}

/// Pause: großer Countdown, was danach kommt, +15 und Überspringen (WA-04).
private struct RestView: View {
    let model: WatchWorkoutModel
    let interval: ClosedRange<Date>

    var body: some View {
        VStack(spacing: 6) {
            Text("Pause")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(timerInterval: interval, countsDown: true)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WatchColor.accent)
                .multilineTextAlignment(.center)
            ProgressView(timerInterval: interval, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .tint(WatchColor.accent)
            if let next = model.current {
                Text("Danach: \(next.exerciseName) · \(next.label)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 6) {
                Button("+15") { model.extendRest() }
                Button {
                    model.skipRest()
                } label: {
                    Image(systemName: "forward.end.fill")
                }
                .accessibilityLabel("Pause überspringen")
            }
        }
        .navigationTitle(model.state.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct IdleView: View {
    let heartRate: Int?

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "dumbbell.fill")
                .font(.title)
                .foregroundStyle(WatchColor.accent)
            Text("Kein Training aktiv")
                .font(.headline)
            Text("Starte ein Training auf dem iPhone, dann erscheint es hier.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let heartRate {
                HeartRateLabel(value: heartRate)
            }
        }
    }
}

private struct DoneView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "flag.checkered")
                .font(.title)
                .foregroundStyle(WatchColor.accent)
            Text("Alle Sätze erledigt")
                .font(.headline)
            Text("Beende das Training auf dem iPhone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

private struct HeartRateLabel: View {
    let value: Int

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "heart.fill")
                .foregroundStyle(WatchColor.heart)
            Text("\(value)")
                .monospacedDigit()
            Text("bpm")
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
        .accessibilityLabel(Text("Puls \(value) Schläge pro Minute"))
    }
}

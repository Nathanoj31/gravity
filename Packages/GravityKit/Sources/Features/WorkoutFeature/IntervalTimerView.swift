import DesignSystem
import Domain
import SwiftUI
import UIKit

/// EMOM/AMRAP-Timer für Calisthenics-Zirkel im Training (CA-10).
///
/// Erst Modus und Dauer wählen, dann läuft der Timer bildschirmfüllend: EMOM zählt jedes Intervall
/// herunter und vibriert beim Wechsel, AMRAP zählt die Gesamtzeit herunter und hat einen großen
/// „+1 Runde“-Knopf. Am Ende landet das Ergebnis in der Trainingsnotiz.
struct IntervalTimerView: View {
    let onFinish: @MainActor (_ summary: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage("intervalTimer.mode") private var modeRaw = IntervalMode.emom.rawValue
    @AppStorage("intervalTimer.minutes") private var minutes = 10
    @AppStorage("intervalTimer.intervalSeconds") private var intervalSeconds = 60
    @State private var startedAt: Date?
    @State private var rounds = 0
    @State private var interval = 0
    @State private var isFinished = false

    static let minuteOptions = [5, 8, 10, 12, 15, 20, 30]
    static let intervalOptions = [30, 45, 60, 90, 120]

    private var mode: IntervalMode {
        IntervalMode(rawValue: modeRaw) ?? .emom
    }

    private var config: IntervalTimerConfig {
        IntervalTimerConfig(mode: mode, minutes: minutes, intervalSeconds: intervalSeconds)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let startedAt {
                    running(since: startedAt)
                } else {
                    setup
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GravityColor.background)
            .navigationTitle(mode.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem(startedAt == nil ? String(localized: "Schließen") : String(localized: "Abbrechen")) { dismiss() }
            }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .gravityHaptic(.restFinished, trigger: interval)
        .gravityHaptic(.selection, trigger: rounds)
        .gravityHaptic(.workoutFinished, trigger: isFinished)
        .gravityTheme()
    }

    // MARK: Einstellen

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GravitySpacing.large) {
                Picker("Modus", selection: $modeRaw) {
                    ForEach(IntervalMode.allCases, id: \.self) { Text($0.displayName).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                Text(mode.explanation)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                optionRow(String(localized: "Dauer"), options: Self.minuteOptions, selection: $minutes) { "\($0) min" }
                if mode == .emom {
                    optionRow(String(localized: "Intervall"), options: Self.intervalOptions, selection: $intervalSeconds) {
                        $0 % 60 == 0 ? "\($0 / 60) min" : "\($0) s"
                    }
                }
                PrimaryActionButton(String(localized: "Starten"), systemImage: "play.fill") {
                    UIApplication.shared.isIdleTimerDisabled = true
                    rounds = 0
                    interval = 1
                    startedAt = .now
                }
            }
            .padding(GravitySpacing.screenHorizontal)
        }
    }

    private func optionRow(
        _ title: String,
        options: [Int],
        selection: Binding<Int>,
        label: @escaping (Int) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(title)
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textPrimary)
            ScrollView(.horizontal) {
                HStack(spacing: GravitySpacing.xSmall) {
                    ForEach(options, id: \.self) { option in
                        let isSelected = selection.wrappedValue == option
                        Button {
                            selection.wrappedValue = option
                        } label: {
                            Text(label(option))
                                .font(.gravity(.subheadline, weight: .semibold).monospacedDigit())
                                .foregroundStyle(isSelected ? GravityColor.background : GravityColor.textPrimary)
                                .padding(.horizontal, GravitySpacing.small)
                                .frame(height: 40)
                                .background(isSelected ? GravityColor.textPrimary : GravityColor.surfaceElevated, in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: Laufender Timer

    private func running(since start: Date) -> some View {
        TimelineView(.periodic(from: start, by: 0.25)) { context in
            let elapsed = context.date.timeIntervalSince(start)
            let status = config.status(elapsed: elapsed)
            VStack(spacing: GravitySpacing.large) {
                if mode == .amrap {
                    amrapClock(status)
                    roundButton
                } else {
                    Spacer(minLength: 0)
                    Text(headline(status))
                        .font(.gravity(.title3, weight: .semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .monospacedDigit()
                    ring(status)
                    Spacer(minLength: 0)
                }
                PrimaryActionButton(
                    status.isFinished ? String(localized: "Fertig") : String(localized: "Beenden und eintragen"),
                    systemImage: "flag.checkered",
                    isProminent: status.isFinished
                ) {
                    finish(elapsed: elapsed)
                }
            }
            .padding(GravitySpacing.screenHorizontal)
            .onChange(of: status.interval) { _, new in interval = new }
            .onChange(of: status.isFinished) { _, finished in
                if finished { isFinished = true }
            }
        }
    }

    private func headline(_ status: IntervalTimerStatus) -> String {
        if status.isFinished { return String(localized: "Zeit um!") }
        switch mode {
        case .emom: return String(localized: "Intervall \(status.interval) von \(config.intervalCount)")
        case .amrap: return String(localized: "Noch \(GravityFormat.clock(status.remainingTotal))")
        }
    }

    private func ring(_ status: IntervalTimerStatus) -> some View {
        let length = mode == .emom ? Double(intervalSeconds) : config.totalSeconds
        let remaining = status.remainingInInterval
        let fraction = length > 0 ? remaining / length : 0
        return ZStack {
            Circle()
                .stroke(GravityColor.surfaceElevated, lineWidth: 14)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(status.isFinished ? GravityColor.Status.success : GravityColor.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: fraction)
            Text(GravityFormat.clock(remaining.rounded(.up)))
                .font(.gravity(size: 72, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
        }
        .frame(width: 260, height: 260)
    }

    /// AMRAP: Restzeit groß oben, ohne Ring, damit der Runden-Knopf viel Platz hat (Variante 13B).
    private func amrapClock(_ status: IntervalTimerStatus) -> some View {
        VStack(spacing: GravitySpacing.xxSmall) {
            Text(status.isFinished ? String(localized: "Zeit um!") : String(localized: "AMRAP · noch"))
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textSecondary)
            Text(GravityFormat.clock(status.remainingTotal.rounded(.up)))
                .font(.gravity(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(status.isFinished ? GravityColor.Status.success : GravityColor.textPrimary)
        }
        .padding(.top, GravitySpacing.xLarge)
    }

    /// Riesiger weißer Knopf für „+1 Runde“: ohne Zielen zu treffen, auch mit Kreide an den Händen.
    /// Oben rechts ein kleiner Knopf zum Zurücknehmen einer Runde.
    private var roundButton: some View {
        Button {
            rounds += 1
        } label: {
            VStack(spacing: GravitySpacing.xxSmall) {
                Text("\(rounds)")
                    .font(.gravity(size: 96, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("Tippen = +1 Runde")
                    .font(.gravity(.headline))
            }
            .foregroundStyle(GravityColor.background)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GravityColor.textPrimary, in: .rect(cornerRadius: 32, style: .continuous))
            .contentShape(.rect(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(rounds) Runden, eine Runde hinzufügen"))
        .overlay(alignment: .topTrailing) {
            Button {
                rounds = max(rounds - 1, 0)
            } label: {
                Text("−1")
                    .font(.gravity(.headline).monospacedDigit())
                    .foregroundStyle(GravityColor.background)
                    .frame(width: 52, height: 40)
                    .background(GravityColor.background.opacity(0.1), in: .capsule)
                    .padding(GravitySpacing.small)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(rounds == 0)
            .accessibilityLabel("Runde abziehen")
        }
        .sensoryFeedback(.increase, trigger: rounds)
        .animation(.snappy, value: rounds)
    }

    private func finish(elapsed: Double) {
        let completed = min(elapsed, config.totalSeconds)
        if completed >= 30 {
            onFinish(config.summary(rounds: mode == .amrap ? rounds : nil, completedSeconds: completed))
        }
        dismiss()
    }
}

import DesignSystem
import Domain
import Persistence
import SwiftUI
import UIKit
import WorkoutSession

/// Kurze Handstand-Einheit mit Halte-Timer im Vollbild (Jonathans Wahl 4C, 10.12.2026).
///
/// Der ganze Bildschirm ist der Knopf: Tippen startet nach 3 s Countdown, Tippen stoppt und merkt den Versuch.
/// So trifft man ihn auch, wenn das iPhone am Boden liegt. ✓ speichert alle Versuche als Zuhause-Einheit
/// (`HomeRoutineLogger`), ✕ verwirft sie. Bei der Zielzeit wird der Bildschirm grün wie beim Halte-Timer im Training.
public struct HandstandSessionView: View {
    private let logger: HomeRoutineLogger
    private let onClose: @MainActor (_ saved: Workout?) -> Void

    private enum Phase: Equatable {
        case idle
        case countdown(Int)
        case holding(Date)
    }

    @State private var exercise: Exercise?
    @State private var phase = Phase.idle
    @State private var attempts: [HoldAttempt] = []
    @State private var countdownTask: Task<Void, Never>?
    @State private var isConfirmingDiscard = false
    @State private var errorMessage: String?

    public init(logger: HomeRoutineLogger, onClose: @escaping @MainActor (_ saved: Workout?) -> Void) {
        self.logger = logger
        self.onClose = onClose
    }

    private var target: Double {
        exercise.map(HomeRoutineLogger.target(for:)) ?? HomeRoutineLogger.defaultHandstandTarget
    }

    private var best: Double? {
        let previous = exercise.flatMap(HomeRoutineLogger.best(of:))
        return ([previous].compactMap { $0 } + attempts.map(\.seconds)).max()
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 0.05, paused: !isHolding)) { context in
            let elapsed = holdingStart.map { context.date.timeIntervalSince($0) } ?? 0
            let reached = isHolding && elapsed >= target
            content(elapsed: elapsed, reached: reached)
                .contentShape(.rect)
                .onTapGesture { tap(at: context.date) }
                .background((reached ? HoldTimerView.reachedFill : GravityColor.background).ignoresSafeArea())
                .animation(.easeInOut(duration: 0.4), value: reached)
                .gravityHaptic(.personalRecord, trigger: reached)
        }
        .safeAreaInset(edge: .top) { topBar }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            exercise = try? logger.handstandExercise()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            countdownTask?.cancel()
        }
        .gravityHaptic(.selection, trigger: phase)
        .gravityHaptic(.setCompleted, trigger: attempts.count)
        .confirmationDialog(
            String(localized: "Versuche verwerfen?"),
            isPresented: $isConfirmingDiscard,
            titleVisibility: .visible
        ) {
            Button(String(localized: "Verwerfen"), role: .destructive) { onClose(nil) }
        } message: {
            Text("Die Einheit wird nicht gespeichert und zählt nicht fürs Wochenziel.")
        }
        .errorAlert($errorMessage)
        .gravityTheme()
    }

    // MARK: - Ansicht

    private var topBar: some View {
        HStack {
            RoundIconButton(String(localized: "Schließen"), systemImage: "xmark") {
                if attempts.isEmpty {
                    onClose(nil)
                } else {
                    isConfirmingDiscard = true
                }
            }
            Spacer()
            Text(String(localized: "Versuch \(attempts.count + (isHolding ? 0 : 1)) · Ziel \(Self.seconds(target))"))
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textSecondary)
                .monospacedDigit()
            Spacer()
            RoundIconButton(String(localized: "Speichern"), systemImage: "checkmark") {
                save()
            }
            .disabled(attempts.isEmpty || isHolding)
            .opacity(attempts.isEmpty || isHolding ? 0.4 : 1)
        }
        .padding(.horizontal, GravitySpacing.medium)
        .padding(.top, GravitySpacing.xSmall)
    }

    private func content(elapsed: Double, reached: Bool) -> some View {
        VStack(spacing: GravitySpacing.medium) {
            Spacer(minLength: 0)
            Text(bigNumber(elapsed: elapsed))
                .font(.gravity(size: 160, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(GravityColor.textPrimary)
                .contentTransition(.numericText())
                .animation(.snappy, value: bigNumber(elapsed: elapsed))
            Text(hint(reached: reached))
                .font(.gravity(.title3, weight: .semibold))
                .foregroundStyle(reached ? GravityColor.Status.success : GravityColor.textSecondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            Text(history)
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.textTertiary)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .padding(.bottom, GravitySpacing.large)
        }
        .padding(.horizontal, GravitySpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func bigNumber(elapsed: Double) -> String {
        switch phase {
        case .countdown(let value): "\(value)"
        case .holding: HoldTimerView.format(elapsed)
        case .idle: attempts.last.map { HoldTimerView.format($0.seconds) } ?? "0"
        }
    }

    private func hint(reached: Bool) -> String {
        switch phase {
        case .countdown:
            return String(localized: "In Position gehen …")
        case .holding:
            if reached { return String(localized: "Ziel geschafft · weiter halten") }
            return String(localized: "Tippe irgendwo zum Stoppen")
        case .idle:
            if attempts.isEmpty { return String(localized: "Tippe irgendwo zum Starten") }
            return String(localized: "Tippe für den nächsten Versuch")
        }
    }

    /// „18 s · 25 s · Bestzeit 31 s“.
    private var history: String {
        var parts = attempts.map { Self.seconds($0.seconds) }
        if let best { parts.append(String(localized: "Bestzeit \(Self.seconds(best))")) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Ablauf

    private var isHolding: Bool {
        if case .holding = phase { return true }
        return false
    }

    private var holdingStart: Date? {
        if case .holding(let start) = phase { return start }
        return nil
    }

    private func tap(at date: Date) {
        switch phase {
        case .idle:
            startCountdown()
        case .countdown:
            countdownTask?.cancel()
            phase = .idle
        case .holding(let start):
            attempts.append(HoldAttempt(startedAt: start, seconds: date.timeIntervalSince(start)))
            phase = .idle
        }
    }

    private func startCountdown() {
        countdownTask?.cancel()
        phase = .countdown(3)
        countdownTask = Task {
            for value in [2, 1] {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                phase = .countdown(value)
            }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            phase = .holding(.now)
        }
    }

    private func save() {
        do {
            let resolved = try exercise ?? logger.handstandExercise()
            onClose(try logger.saveHandstand(attempts, exercise: resolved))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// „25 s“ bzw. „1:05“.
    static func seconds(_ value: Double) -> String {
        value < 60 ? "\(Int(value.rounded(.down))) s" : GravityFormat.clock(value.rounded(.down))
    }
}

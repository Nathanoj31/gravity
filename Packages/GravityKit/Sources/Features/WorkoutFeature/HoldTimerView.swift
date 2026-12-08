import DesignSystem
import SwiftUI
import UIKit

/// Stoppuhr für Halte-Übungen wie Front Lever, L-Sit oder Handstand (CA-02).
///
/// Erst 3 Sekunden Countdown zum In-Position-Gehen, dann läuft die Zeit. Bei der Zielzeit vibriert es
/// und der Ring wird grün; die Uhr läuft weiter. Ein Tipp irgendwo auf den Bildschirm stoppt und hakt
/// den Satz ab. Bewusst bildschirmfüllend, damit man ihn beim Loslassen ohne Zielen trifft.
struct HoldTimerView: View {
    let title: String
    /// Zielzeit in Sekunden (vorheriger Satz, letztes Mal oder Plan).
    let target: Double?
    let onStop: @MainActor (_ seconds: Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var countdown = Int(Self.countdownSeconds)
    @State private var holdStartedAt: Date?
    @State private var targetReached = false

    static let countdownSeconds: Double = 3

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.05)) { context in
            let elapsed = holdStartedAt.map { context.date.timeIntervalSince($0) } ?? 0
            content(elapsed: elapsed)
                .contentShape(.rect)
                .onTapGesture { stop(at: context.date) }
        }
        .background(GravityColor.background.ignoresSafeArea())
        .overlay(alignment: .topLeading) { closeButton }
        .task { await run() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .gravityHaptic(.selection, trigger: countdown)
        .gravityHaptic(.setCompleted, trigger: holdStartedAt != nil)
        .gravityHaptic(.personalRecord, trigger: targetReached)
        .gravityTheme()
    }

    private func content(elapsed: Double) -> some View {
        VStack(spacing: GravitySpacing.large) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(GravityColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            ZStack {
                Circle()
                    .stroke(GravityColor.surfaceElevated, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: progress(elapsed))
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                centerText(elapsed: elapsed)
            }
            .frame(width: 280, height: 280)
            Text(hint)
                .font(.headline)
                .foregroundStyle(GravityColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(GravitySpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func centerText(elapsed: Double) -> some View {
        VStack(spacing: GravitySpacing.xxSmall) {
            if holdStartedAt == nil {
                Text("\(countdown)")
                    .font(.system(size: 110, weight: .bold, design: .rounded))
                    .foregroundStyle(GravityColor.textPrimary)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: countdown)
            } else {
                Text(Self.format(elapsed))
                    .font(.system(size: 76, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(targetReached ? GravityColor.Status.success : GravityColor.textPrimary)
            }
            if let target {
                Text("Ziel \(GravityFormat.clock(target))")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(GravityColor.textTertiary)
            }
        }
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(GravityColor.surfaceElevated, in: .circle)
        }
        .buttonStyle(.plain)
        .padding(GravitySpacing.medium)
        .accessibilityLabel("Abbrechen")
    }

    private var hint: String {
        if holdStartedAt == nil { return String(localized: "In Position gehen …") }
        return targetReached ? String(localized: "Ziel erreicht! Tippen zum Stoppen") : String(localized: "Tippen zum Stoppen")
    }

    private var ringColor: Color {
        targetReached ? GravityColor.Status.success : GravityColor.accent
    }

    private func progress(_ elapsed: Double) -> Double {
        guard holdStartedAt != nil else { return 0 }
        guard let target, target > 0 else { return 1 }
        return min(elapsed / target, 1)
    }

    /// Countdown, Start und Ziel nacheinander; bricht ab, sobald die Ansicht schließt.
    private func run() async {
        do {
            while countdown > 1 {
                try await Task.sleep(for: .seconds(1))
                countdown -= 1
            }
            try await Task.sleep(for: .seconds(1))
            holdStartedAt = .now
            if let target, target > 0 {
                try await Task.sleep(for: .seconds(target))
                targetReached = true
            }
        } catch {
            return
        }
    }

    private func stop(at date: Date) {
        guard let holdStartedAt else { return }
        onStop(date.timeIntervalSince(holdStartedAt))
        dismiss()
    }

    /// Sekunden mit Zehnteln unter einer Minute („12,3“), darüber als Uhrzeit.
    static func format(_ seconds: Double) -> String {
        guard seconds < 60 else { return GravityFormat.clock(seconds) }
        let tenths = (max(seconds, 0) * 10).rounded(.down) / 10
        return tenths.formatted(.number.precision(.fractionLength(1)))
    }
}

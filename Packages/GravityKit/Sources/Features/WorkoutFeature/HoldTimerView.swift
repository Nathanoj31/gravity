import DesignSystem
import SwiftUI
import UIKit

/// Stoppuhr für Halte-Übungen wie Front Lever, L-Sit oder Handstand (CA-02).
///
/// Erst 3 Sekunden Countdown zum In-Position-Gehen, dann läuft die Zeit als riesige Zahl in ganzen
/// Sekunden, aus zwei Metern lesbar (Variante 12C). Bei der Zielzeit vibriert es und der ganze Bildschirm
/// wird grün; die Uhr läuft weiter. Ein Tipp irgendwo stoppt und hakt den Satz ab (gespeichert wird
/// die genaue Zeit). Bewusst bildschirmfüllend, damit man ihn beim Loslassen ohne Zielen trifft.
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
        .background((targetReached ? Self.reachedFill : GravityColor.background).ignoresSafeArea())
        .animation(.easeInOut(duration: 0.4), value: targetReached)
        .overlay(alignment: .topLeading) { closeButton }
        .task { await run() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .gravityHaptic(.selection, trigger: countdown)
        .gravityHaptic(.setCompleted, trigger: holdStartedAt != nil)
        .gravityHaptic(.personalRecord, trigger: targetReached)
        .gravityTheme()
    }

    /// Dunkles Grün für „Ziel geschafft“, hell genug, um es aus dem Augenwinkel zu sehen.
    static let reachedFill = Color(hex: 0x173D22)

    private func content(elapsed: Double) -> some View {
        VStack(spacing: GravitySpacing.medium) {
            Spacer(minLength: 0)
            Text(title)
                .font(.gravity(.title3, weight: .semibold))
                .foregroundStyle(targetReached ? Self.reachedText : GravityColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text(holdStartedAt == nil ? "\(countdown)" : Self.format(elapsed))
                .font(.gravity(size: 180, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(GravityColor.textPrimary)
                .contentTransition(.numericText(countsDown: holdStartedAt == nil))
                .animation(.snappy, value: holdStartedAt == nil ? countdown : Int(elapsed))
            Text(status)
                .font(.gravity(.title3, weight: .bold).monospacedDigit())
                .foregroundStyle(targetReached ? GravityColor.Status.success : GravityColor.textTertiary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            Text(hint)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(targetReached ? Self.reachedText : GravityColor.textTertiary)
        }
        .padding(GravitySpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static let reachedText = Color(hex: 0xBFE8C8)

    /// Unter der Zahl: Ziel bzw. „Ziel geschafft · weiter halten“.
    private var status: String {
        if targetReached { return String(localized: "Ziel geschafft · weiter halten") }
        if let target { return String(localized: "Ziel \(GravityFormat.clock(target))") }
        return holdStartedAt == nil ? "" : String(localized: "Sekunden")
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.gravity(.body, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(GravityColor.surfaceElevated, in: .circle)
        }
        .buttonStyle(.plain)
        .padding(GravitySpacing.medium)
        .accessibilityLabel("Abbrechen")
    }

    private var hint: String {
        holdStartedAt == nil ? String(localized: "In Position gehen …") : String(localized: "Tippen irgendwo = Stopp")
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

    /// Ganze Sekunden unter einer Minute („21“), darüber als Uhrzeit („1:05“).
    static func format(_ seconds: Double) -> String {
        let whole = max(seconds, 0).rounded(.down)
        guard whole < 60 else { return GravityFormat.clock(whole) }
        return "\(Int(whole))"
    }
}

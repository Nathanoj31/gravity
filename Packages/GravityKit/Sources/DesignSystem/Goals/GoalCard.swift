import Domain
import SwiftUI

/// Ein Ziel mit Fortschritt und Prognose (AN-17), z. B. auf Home, in der Zielübersicht und auf der Übungsseite.
///
/// Oben Übung und Zielwert, darunter der Bestwert als große Zahl, ein Balken bis zum Ziel und die Prognose
/// („Ca. Mitte März · +1,2 kg pro Woche“). Erreichte Ziele sind grün.
public struct GoalCard: View {
    private let progress: GoalProgress
    private let exerciseName: String?
    private let kind: ExerciseKind?
    private let isCompact: Bool

    /// - Parameter isCompact: ohne Tempo-Zeile, z. B. auf Home.
    public init(progress: GoalProgress, exerciseName: String?, kind: ExerciseKind?, isCompact: Bool = false) {
        self.progress = progress
        self.exerciseName = exerciseName
        self.kind = kind
        self.isCompact = isCompact
    }

    private var goal: TrainingGoal { progress.goal }

    private var isReached: Bool {
        if case .reached = progress.forecast { return true }
        return false
    }

    private var tint: Color {
        isReached ? GravityColor.Status.success : GravityColor.Data.records
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Text(exerciseName ?? goal.exerciseName)
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: GravitySpacing.small)
                Label(GoalFormat.target(goal, kind: kind), systemImage: isReached ? "checkmark.circle.fill" : "flag.checkered")
                    .font(.gravity(.subheadline, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tint)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                Text(bestText)
                    .font(.gravity(.title2, weight: .semibold).monospacedDigit())
                    .foregroundStyle(progress.best == nil ? GravityColor.textTertiary : GravityColor.textPrimary)
                if let remaining = remainingText {
                    Text(remaining)
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            MiniProgressBar(fraction: progress.fraction, color: tint, height: 6)
            forecastLine
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var bestText: String {
        guard let best = progress.best else { return "–" }
        return GoalFormat.value(best, metric: goal.metric, kind: kind)
    }

    private var remainingText: String? {
        if isReached { return String(localized: "Ziel erreicht") }
        guard let remaining = progress.remaining else { return String(localized: "Noch kein Wert") }
        return String(localized: "noch \(GoalFormat.value(remaining, metric: goal.metric, kind: nil))")
    }

    @ViewBuilder private var forecastLine: some View {
        let text = GoalFormat.forecast(progress.forecast)
        HStack(spacing: GravitySpacing.xxSmall) {
            Image(systemName: icon)
                .foregroundStyle(tint)
            Text(text)
                .foregroundStyle(GravityColor.textSecondary)
            if !isCompact, case .expected(_, let gain) = progress.forecast {
                Text("· \(GoalFormat.weeklyGain(gain, metric: goal.metric))")
                    .foregroundStyle(GravityColor.textTertiary)
            }
        }
        .font(.gravity(.footnote, weight: .medium))
        .lineLimit(2)
    }

    private var icon: String {
        switch progress.forecast {
        case .reached: "checkmark.seal.fill"
        case .expected: "calendar"
        case .stalled: "pause.circle"
        case .beyondHorizon: "hourglass"
        case .needsData: "chart.dots.scatter"
        }
    }
}

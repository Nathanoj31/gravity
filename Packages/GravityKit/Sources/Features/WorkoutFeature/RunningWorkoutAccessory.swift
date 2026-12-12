import DesignSystem
import Domain
import SwiftUI
import WorkoutSession

/// „Läuft gerade“-Leiste über der Tab-Leiste (NAV-03): aktuelle Übung, Dauer bzw. Pause, Spindnummer.
/// Ein Tipp öffnet die Live-Workout-Ansicht.
public struct RunningWorkoutAccessory: View {
    private let session: WorkoutSessionController
    private let onOpen: @MainActor () -> Void

    public init(session: WorkoutSessionController, onOpen: @escaping @MainActor () -> Void) {
        self.session = session
        self.onOpen = onOpen
    }

    public var body: some View {
        Button(action: onOpen) {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: session.restTimer == nil ? "dumbbell.fill" : "timer")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(session.editor?.currentExercise?.exercise?.name ?? String(localized: "Training läuft"))
                        .font(.gravity(.subheadline, weight: .semibold))
                        .lineLimit(1)
                    if let locker = session.editor?.workout.lockerNumber {
                        Text("Spind \(locker)")
                            .font(.gravity(.caption))
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                }
                Spacer(minLength: GravitySpacing.xSmall)
                timerText
                    .font(.gravity(.subheadline, weight: .bold).monospacedDigit())
            }
            .padding(.horizontal, GravitySpacing.medium)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Öffnet das laufende Training"))
    }

    @ViewBuilder private var timerText: some View {
        if let timer = session.restTimer {
            Text(timerInterval: Date.now...max(timer.endsAt, .now), countsDown: true)
                .foregroundStyle(.tint)
        } else if let start = session.editor?.workout.startedAt {
            Text(start, style: .timer)
        }
    }
}

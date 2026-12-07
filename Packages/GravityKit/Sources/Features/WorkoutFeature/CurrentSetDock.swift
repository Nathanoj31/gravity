import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Schwebende Leiste am unteren Rand des Live-Workouts.
///
/// Ohne Pause zeigt sie den nächsten Satz mit seinen Werten und einen großen Knopf zum Abhaken; das ist der
/// einzige Haken für diesen Satz (die Zeile in der Karte zeigt dann keinen). Während der Pause zeigt sie den
/// Countdown mit ±15 s und „Überspringen“ (WO-11, WO-12). Ist alles erledigt, bietet sie „Beenden“ an.
struct CurrentSetDock: View {
    let session: WorkoutSessionController
    let editor: WorkoutEditor
    let onFinish: @MainActor () -> Void

    var body: some View {
        let entry = editor.currentExercise
        Group {
            if let timer = session.restTimer {
                RestDockContent(session: session, timer: timer, upcoming: upcomingText(for: entry))
            } else if let entry {
                setContent(entry)
            }
        }
        .padding(GravitySpacing.small)
        .glassEffect(.regular.tint(GravityColor.surface.opacity(0.6)), in: .rect(cornerRadius: 28, style: .continuous))
        .animation(.snappy, value: session.restTimer)
    }

    // MARK: Nächster Satz

    private func setContent(_ entry: WorkoutExercise) -> some View {
        let position = editor.setPosition(in: entry)
        let exercise = entry.exercise
        return HStack(spacing: GravitySpacing.small) {
            ExerciseThumbnail(entry: entry, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise?.name ?? String(localized: "Gelöschte Übung"))
                    .font(.headline)
                    .foregroundStyle(GravityColor.textPrimary)
                Text(detail(for: entry, position: position))
                    .font(.subheadline)
                    .foregroundStyle(GravityColor.textSecondary)
                    .monospacedDigit()
            }
            .lineLimit(1)
            Spacer(minLength: GravitySpacing.xSmall)
            if position != .allDone {
                Button {
                    session.completeNextSet()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(GravityColor.Action.primary, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Satz abhaken")
            } else if isWorkoutDone {
                Button(action: onFinish) {
                    Text("Beenden")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, GravitySpacing.medium)
                        .frame(height: 52)
                        .background(GravityColor.Action.primary, in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Training beenden")
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(GravityColor.Status.success)
                    .padding(.trailing, GravitySpacing.xxSmall)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Alle Sätze aller Übungen abgehakt.
    private var isWorkoutDone: Bool {
        let groups = editor.exercises.flatMap(\.setGroups)
        return !groups.isEmpty && groups.allSatisfy(\.isCompleted)
    }

    private func detail(for entry: WorkoutExercise, position: SetPosition) -> String {
        guard let values = editor.nextValues(in: entry) else { return position.label }
        let text = SetValuesFormat.describe(values, kind: entry.exercise?.kind ?? .weightReps, includesRIR: false)
        return "\(position.label) · \(text)"
    }

    /// „Danach: Bankdrücken · Satz 2 von 4“ während der Pause.
    private func upcomingText(for entry: WorkoutExercise?) -> String? {
        guard let entry, let name = entry.exercise?.name else { return nil }
        let position = editor.setPosition(in: entry)
        if position == .allDone, let next = editor.upcomingExercise(after: entry)?.exercise?.name {
            return String(localized: "Danach: \(next)")
        }
        return String(localized: "Danach: \(name) · \(position.label)")
    }
}

/// Pausen-Inhalt der Leiste: Ring mit Restzeit, Countdown und Knöpfe.
private struct RestDockContent: View {
    let session: WorkoutSessionController
    let timer: RestTimer
    let upcoming: String?

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            ZStack {
                ProgressView(timerInterval: timer.startedAt...max(timer.endsAt, timer.startedAt), countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(GravityColor.accent)
                Image(systemName: "timer")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.tint)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(timerInterval: Date.now...max(timer.endsAt, .now), countsDown: true)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
                if let upcoming {
                    Text(upcoming)
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: GravitySpacing.xxSmall)
            adjustButton(seconds: -RestTimer.adjustmentStep, title: "−15")
            adjustButton(seconds: RestTimer.adjustmentStep, title: "+15")
            Button {
                session.skipRest()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(GravityColor.accent, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pause überspringen")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pause")
    }

    private func adjustButton(seconds: TimeInterval, title: String) -> some View {
        Button {
            session.adjustRest(by: seconds)
        } label: {
            Text(title)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(GravityColor.surfaceElevated, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(seconds < 0 ? "15 Sekunden weniger" : "15 Sekunden mehr")
    }
}

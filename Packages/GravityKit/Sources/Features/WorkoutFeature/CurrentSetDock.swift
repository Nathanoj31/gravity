import DesignSystem
import Domain
import HealthService
import Persistence
import SwiftUI
import WorkoutSession

/// Schwebende Leiste am unteren Rand des Live-Workouts, aufgebaut wie bei Bevel: links eine Kapsel mit
/// Übung, Satz und Puls, rechts ein runder Knopf.
///
/// Ohne Pause zeigt sie den nächsten Satz mit seinen Werten; der Knopf hakt ihn ab. Das ist der einzige Haken
/// für diesen Satz (die Zeile in der Karte zeigt dann keinen). Während der Pause zeigt sie „Pause“ mit
/// Countdown, Fortschrittsbalken, ±15 s und darunter vollständig, was danach kommt; der Knopf überspringt
/// die Pause (WO-11, WO-12). Ist alles erledigt, wird der Knopf zur Zielflagge zum Fertigstellen.
struct CurrentSetDock: View {
    let session: WorkoutSessionController
    let editor: WorkoutEditor
    let heartRate: HeartRateReading?
    let onFinish: @MainActor () -> Void

    var body: some View {
        let entry = editor.currentExercise
        Group {
            if let timer = session.restTimer {
                RestDockContent(session: session, timer: timer, upcoming: upcomingText(for: entry))
            } else if isWorkoutDone {
                doneContent
            } else if let entry {
                setContent(entry)
            }
        }
        .animation(.snappy, value: session.restTimer)
    }

    // MARK: Nächster Satz

    private func setContent(_ entry: WorkoutExercise) -> some View {
        let position = editor.setPosition(in: entry)
        return HStack(spacing: GravitySpacing.xSmall) {
            DockPanel {
                HStack(spacing: GravitySpacing.small) {
                    ExerciseThumbnail(entry: entry, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                            .font(.headline)
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(detail(for: entry, position: position))
                            .font(.subheadline)
                            .foregroundStyle(GravityColor.textSecondary)
                            .monospacedDigit()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    HeartRateBadge(reading: heartRate)
                }
            }
            if position == .allDone {
                // Übung fertig, aber andere Übungen haben noch offene Sätze.
                Image(systemName: "checkmark")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(GravityColor.Status.success)
                    .frame(width: DockButton.size, height: DockButton.size)
                    .glassEffect(.regular.tint(GravityColor.surface.opacity(0.6)), in: .circle)
                    .accessibilityHidden(true)
            } else {
                DockButton(systemImage: "checkmark", isProminent: true, label: "Satz abhaken") {
                    session.completeNextSet()
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var doneContent: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            DockPanel {
                HStack(spacing: GravitySpacing.small) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(GravityColor.Status.success)
                        .accessibilityHidden(true)
                    Text("Alle Sätze erledigt")
                        .font(.headline)
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    HeartRateBadge(reading: heartRate)
                }
            }
            DockButton(systemImage: "flag.checkered", isProminent: true, label: "Training fertigstellen", action: onFinish)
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

    /// „Bankdrücken · Satz 2 von 4“ während der Pause.
    private func upcomingText(for entry: WorkoutExercise?) -> String? {
        guard let entry, let name = entry.exercise?.name else { return nil }
        let position = editor.setPosition(in: entry)
        if position == .allDone {
            return editor.upcomingExercise(after: entry)?.exercise?.name
        }
        return "\(name) · \(position.label)"
    }
}

/// Glas-Kapsel der Leiste.
private struct DockPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, GravitySpacing.xSmall)
            .frame(maxWidth: .infinity, minHeight: DockButton.size, alignment: .leading)
            .glassEffect(.regular.tint(GravityColor.surface.opacity(0.6)), in: .rect(cornerRadius: 28, style: .continuous))
    }
}

/// Runder Knopf rechts neben der Kapsel. Nur der Hauptknopf (Abhaken, Fertigstellen) trägt die Akzentfarbe.
private struct DockButton: View {
    static let size: CGFloat = 60

    let systemImage: String
    var isProminent = false
    let label: LocalizedStringKey
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            icon
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    @ViewBuilder private var icon: some View {
        let image = Image(systemName: systemImage)
            .font(.title3.weight(.bold))
            .frame(width: Self.size, height: Self.size)
        if isProminent {
            image
                .foregroundStyle(.white)
                .background(GravityColor.Action.primary, in: .circle)
        } else {
            image
                .foregroundStyle(GravityColor.textPrimary)
                .glassEffect(.regular.tint(GravityColor.surface.opacity(0.6)), in: .circle)
        }
    }
}

/// Aktueller Puls, klar beschriftet: Herz, Zahl und „bpm“ darunter, damit die Zahl nicht für sich steht.
/// Ohne frischen Wert bleibt er weg.
private struct HeartRateBadge: View {
    /// Herzrot wie in der Live Activity, bewusst nicht die Akzentfarbe.
    private static let heartColor = Color(hex: 0xFF375F)

    let reading: HeartRateReading?

    var body: some View {
        if let reading, reading.isFresh() {
            VStack(alignment: .trailing, spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.caption)
                        .foregroundStyle(Self.heartColor)
                        .symbolEffect(.pulse, options: .repeating)
                    Text("\(reading.beatsPerMinute)")
                        .font(.system(.headline, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                        .contentTransition(.numericText())
                }
                Text("bpm")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Puls \(reading.beatsPerMinute) Schläge pro Minute"))
        }
    }
}

/// Pausen-Inhalt der Leiste: „Pause“ mit Countdown, ±15 s, Fortschrittsbalken und darunter vollständig,
/// was als Nächstes kommt. Rechts der Knopf zum Überspringen.
private struct RestDockContent: View {
    let session: WorkoutSessionController
    let timer: RestTimer
    let upcoming: String?

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            DockPanel {
                VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                    HStack(spacing: GravitySpacing.xSmall) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Pause")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(GravityColor.textSecondary)
                            Text(timerInterval: Date.now...max(timer.endsAt, .now), countsDown: true)
                                .font(.system(.title2, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(GravityColor.textPrimary)
                        }
                        Spacer(minLength: 0)
                        adjustButton(seconds: -RestTimer.adjustmentStep, title: "−15")
                        adjustButton(seconds: RestTimer.adjustmentStep, title: "+15")
                    }
                    ProgressView(timerInterval: timer.startedAt...max(timer.endsAt, timer.startedAt), countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .progressViewStyle(.linear)
                    .tint(GravityColor.textPrimary)
                    .accessibilityHidden(true)
                    if let upcoming {
                        Text("Als Nächstes: \(upcoming)")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(GravityColor.textSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, GravitySpacing.xxSmall)
            }
            DockButton(systemImage: "forward.end.fill", label: "Pause überspringen") {
                session.skipRest()
            }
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

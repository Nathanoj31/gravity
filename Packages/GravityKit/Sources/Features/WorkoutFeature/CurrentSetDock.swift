import DesignSystem
import Domain
import HealthService
import Persistence
import ProgressionEngine
import SwiftUI
import WorkoutSession

/// Schwebende Leiste am unteren Rand des Live-Workouts, aufgebaut wie bei Bevel: eine Kapsel mit
/// Übung, Satz und Puls.
///
/// Ohne Pause zeigt sie nur, was gerade dran ist (nächster Satz mit Werten). Abgehakt wird jeder Satz in
/// seiner Zeile, die Leiste hat dafür keinen Knopf. Während der Pause zeigt sie „Pause“ mit Countdown,
/// Fortschrittsbalken, darunter vollständig, was danach kommt, oben rechts in der Karte −15, +15 und
/// Überspringen (WO-11, WO-12). Ist alles erledigt, erscheint rechts die Zielflagge zum Fertigstellen.
struct CurrentSetDock: View {
    let session: WorkoutSessionController
    let editor: WorkoutEditor
    let heartRate: HeartRateReading?
    let onFinish: @MainActor () -> Void

    var body: some View {
        let entry = editor.currentExercise
        Group {
            if let timer = session.restTimer {
                RestDockContent(session: session, timer: timer, upcoming: editor.upcomingSet())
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
        return DockPanel {
            HStack(spacing: GravitySpacing.small) {
                ExerciseThumbnail(entry: entry, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(detail(for: entry, position: position))
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                        .monospacedDigit()
                }
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                HeartRateBadge(reading: heartRate)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var doneContent: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            DockPanel {
                HStack(spacing: GravitySpacing.small) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.gravity(.title2))
                        .foregroundStyle(GravityColor.Status.success)
                        .accessibilityHidden(true)
                    Text("Alle Sätze erledigt")
                        .font(.gravity(.headline))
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
            .font(.gravity(.title3, weight: .bold))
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
                        .font(.gravity(.caption))
                        .foregroundStyle(Self.heartColor)
                        .symbolEffect(.pulse, options: .repeating)
                    Text("\(reading.beatsPerMinute)")
                        .font(.gravity(.headline, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                        .contentTransition(.numericText())
                }
                Text("bpm")
                    .font(.gravity(.caption2, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Puls \(reading.beatsPerMinute) Schläge pro Minute"))
        }
    }
}

/// Pausen-Inhalt der Leiste: „Pause“ mit Countdown, Fortschrittsbalken und darunter vollständig, was als
/// Nächstes kommt: Übung, Satz, Gewicht, Geräte-Einstellungen und Scheiben, damit man in der Pause schon alles
/// vorbereiten kann (EX-12, WO-05). Oben rechts in derselben Karte −15, +15 und ein weißer Knopf, der die
/// Pause überspringt (WO-11, WO-12). Kein eigener runder Knopf mehr neben der Karte.
private struct RestDockContent: View {
    let session: WorkoutSessionController
    let timer: RestTimer
    let upcoming: UpcomingSet?

    var body: some View {
        DockPanel {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                HStack(spacing: GravitySpacing.xSmall) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Pause")
                            .font(.gravity(.caption, weight: .semibold))
                            .foregroundStyle(GravityColor.textSecondary)
                        Text(timerInterval: Date.now...max(timer.endsAt, .now), countsDown: true)
                            .font(.gravity(.title2, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textPrimary)
                    }
                    Spacer(minLength: 0)
                    adjustButton(seconds: -RestTimer.adjustmentStep, title: "−15")
                    adjustButton(seconds: RestTimer.adjustmentStep, title: "+15")
                    skipButton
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
                    UpcomingSetInfo(upcoming: upcoming)
                }
            }
            .padding(.vertical, GravitySpacing.xxSmall)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pause")
    }

    private func adjustButton(seconds: TimeInterval, title: String) -> some View {
        Button {
            session.adjustRest(by: seconds)
        } label: {
            Text(title)
                .font(.gravity(.subheadline, weight: .bold).monospacedDigit())
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(GravityColor.surfaceElevated, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(seconds < 0 ? "15 Sekunden weniger" : "15 Sekunden mehr")
    }

    /// Weißer Kreis neben ±15, der einzige gefüllte Knopf der Karte: im Gym der häufigste Griff in der Pause.
    private var skipButton: some View {
        Button {
            session.skipRest()
        } label: {
            Image(systemName: "forward.end.fill")
                .font(.gravity(.subheadline, weight: .bold))
                .foregroundStyle(GravityColor.background)
                .frame(width: 44, height: 44)
                .background(GravityColor.textPrimary, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pause überspringen")
    }
}

/// „Als Nächstes“ in der Pause: Übung und Satz, darunter Gewicht × Wdh. und Geräte-Einstellungen,
/// bei Scheiben-Übungen die Scheiben als Grafik.
private struct UpcomingSetInfo: View {
    let upcoming: UpcomingSet

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text("Als Nächstes: \(title)")
                .font(.gravity(.footnote, weight: .medium))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.gravity(.footnote, weight: .semibold).monospacedDigit())
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let plates = upcoming.plates {
                PlateStackView(platesPerSide: plates.platesPerSide, scale: 0.75)
            }
        }
    }

    /// „Bankdrücken · Satz 2 von 4“.
    private var title: String {
        let name = upcoming.entry.exercise?.name ?? String(localized: "Übung")
        return "\(name) · \(upcoming.position.label)"
    }

    /// „80 kg × 8 · Sitz 4 · Lehne 2“; Einstellungen nur, wenn welche hinterlegt sind.
    private var detail: String? {
        let kind = upcoming.entry.exercise?.kind ?? .weightReps
        let values = upcoming.values.map { SetValuesFormat.describe($0, kind: kind, includesRIR: false) }
        let parts = [values, upcoming.machineSettings.isEmpty ? nil : upcoming.machineSettings.summary]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

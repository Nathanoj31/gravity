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
/// seiner Zeile, die Leiste hat dafür keinen Knopf. Während der Pause zeigt sie einen großen Ring mit
/// Countdown, darunter −15 s, +15 s und Weiter und klein, was danach kommt (WO-11, WO-12). Ist alles erledigt, erscheint rechts die Zielflagge zum Fertigstellen.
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

/// Fläche der Leiste: Schwarz mit Eckmarken wie jede Kachel (Runde 5, Wahl 7B vom 13.12.2026).
private struct DockPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, GravitySpacing.xSmall)
            .frame(maxWidth: .infinity, minHeight: DockButton.size, alignment: .leading)
            .background(GravityColor.background, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            .panelSurface()
            .shadow(color: .black.opacity(0.6), radius: 16, y: 6)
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
                .background(GravityColor.background, in: .circle)
                .outlineBackground(.circle)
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

/// Pausen-Inhalt der Leiste (Design-Runde 4, 11B): großer Ring mit Countdown in der Mitte, gut aus der
/// Entfernung lesbar, darunter −15 s, +15 s und „Weiter“ (WO-11, WO-12). Klein darunter, was als Nächstes kommt:
/// Übung, Satz, Gewicht, Geräte-Einstellungen und Scheiben (EX-12, WO-05), damit man alles vorbereiten kann.
private struct RestDockContent: View {
    let session: WorkoutSessionController
    let timer: RestTimer
    let upcoming: UpcomingSet?

    var body: some View {
        DockPanel {
            VStack(spacing: GravitySpacing.small) {
                RestRing(timer: timer)
                    .frame(width: 150, height: 150)
                    .frame(maxWidth: .infinity)
                HStack(spacing: GravitySpacing.xSmall) {
                    chip("−15 s", label: "15 Sekunden weniger") { session.adjustRest(by: -RestTimer.adjustmentStep) }
                    chip("+15 s", label: "15 Sekunden mehr") { session.adjustRest(by: RestTimer.adjustmentStep) }
                    chip("Weiter", label: "Pause überspringen", isProminent: true) { session.skipRest() }
                }
                if let upcoming {
                    UpcomingSetInfo(upcoming: upcoming)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, GravitySpacing.xxSmall)
                        .overlay(alignment: .top) { GravityColor.gridLine.frame(height: 1).offset(y: -GravitySpacing.xxSmall) }
                }
            }
            .padding(.vertical, GravitySpacing.xSmall)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pause")
    }

    /// Kontur-Kapsel; „Weiter“ weiß gefüllt, weil es im Gym der häufigste Griff in der Pause ist.
    private func chip(_ title: String, label: LocalizedStringKey, isProminent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.gravity(.subheadline, weight: .bold).monospacedDigit())
                .foregroundStyle(isProminent ? GravityColor.background : GravityColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isProminent ? GravityColor.textPrimary : .clear, in: .capsule)
                .overlay {
                    if !isProminent { Capsule().strokeBorder(GravityColor.outline, lineWidth: 1.5) }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

/// Ring, der sich während der Pause leert, mit Countdown und „Pause“ in der Mitte.
private struct RestRing: View {
    let timer: RestTimer

    var body: some View {
        ZStack {
            Circle()
                .stroke(GravityColor.textPrimary.opacity(0.1), lineWidth: 8)
            TimelineView(.animation(minimumInterval: 0.2)) { context in
                Circle()
                    .trim(from: 0, to: remaining(at: context.date))
                    .stroke(.tint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text(timerInterval: Date.now...max(timer.endsAt, .now), countsDown: true)
                    .font(.gravity(size: 40, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("Pause")
                    .font(.gravity(.caption, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .padding(.horizontal, GravitySpacing.medium)
        }
        .accessibilityElement(children: .combine)
    }

    /// Anteil der Pause, der noch bleibt (1 = gerade begonnen).
    private func remaining(at date: Date) -> CGFloat {
        let total = timer.endsAt.timeIntervalSince(timer.startedAt)
        guard total > 0 else { return 0 }
        return CGFloat(min(max(timer.endsAt.timeIntervalSince(date) / total, 0), 1))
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

import DesignSystem
import Persistence
import SwiftUI
import WorkoutSession

/// Bestätigung „Training fertigstellen?“ als ruhiges Sheet statt Systemdialog.
///
/// Zeigt kurz, was gesichert wird (Dauer, Sätze, Volumen) und erinnert an den Spind. Die Hauptaktion
/// sitzt groß unten, „Weiter trainieren“ daneben als zweite Wahl. Verwerfen ist bewusst klein, rot
/// und fragt noch einmal nach, weil es alle Sätze löscht.
struct FinishWorkoutSheet: View {
    let editor: WorkoutEditor
    let onFinish: @MainActor () -> Void
    let onDiscard: @MainActor () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingDiscard = false
    @State private var contentHeight: CGFloat = 420

    private var isEmpty: Bool {
        editor.workout.isEmptySession
    }

    var body: some View {
        VStack(spacing: GravitySpacing.large) {
            heading
            stats
            if let locker = editor.workout.lockerNumber {
                lockerNote(locker)
            }
            actions
        }
        .padding(.horizontal, GravitySpacing.screenHorizontal)
        .padding(.top, GravitySpacing.xLarge)
        .padding(.bottom, GravitySpacing.small)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
        .gravitySheet()
        .confirmationDialog("Training verwerfen?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive) { onDiscard() }
        } message: {
            Text("Alle Sätze dieses Trainings werden gelöscht.")
        }
    }

    private var heading: some View {
        VStack(spacing: GravitySpacing.small) {
            Image(systemName: "flag.checkered")
                .font(.gravity(.title2, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 56, height: 56)
                .outlineBackground(.circle)
                .accessibilityHidden(true)
            Text("Training fertigstellen?")
                .font(.gravity(.title2, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
            if editor.isEverythingDone {
                Text("Alle Sätze erledigt. Starke Einheit!")
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
            } else if isEmpty {
                Text("Noch kein Satz abgehakt. Ein leeres Training zählt nicht und wird nicht gesichert.")
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Dauer, Sätze und Volumen nebeneinander, offen ohne Linien wie die Zusammenfassung.
    private var stats: some View {
        let groups = editor.exercises.flatMap(\.setGroups)
        let done = groups.count(where: \.isCompleted)
        let volume = editor.workout.totals.volume
        return HStack(alignment: .top, spacing: GravitySpacing.small) {
            stat(title: "Dauer") {
                Text(editor.workout.startedAt, style: .timer)
            }
            stat(title: "Sätze") {
                Text("\(done)/\(groups.count)")
            }
            if volume > 0 {
                stat(title: "Volumen") {
                    Text(GravityFormat.volume(volume))
                }
            }
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
    }

    private func stat(title: LocalizedStringKey, value: () -> Text) -> some View {
        VStack(spacing: 2) {
            value()
                .font(.gravity(.title3, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.gravity(.caption, weight: .medium))
                .foregroundStyle(GravityColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Spind-Erinnerung neutral, nicht rot (gravity-live-workout).
    private func lockerNote(_ locker: String) -> some View {
        HStack(spacing: GravitySpacing.small) {
            Image(systemName: "lock.fill")
                .foregroundStyle(GravityColor.textSecondary)
                .accessibilityHidden(true)
            Text("Dein Spind: \(locker)")
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, GravitySpacing.medium)
        .frame(minHeight: 48)
        .outlineBackground(.rect(cornerRadius: GravityRadius.icon, style: .continuous))
    }

    private var actions: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            if !isEmpty {
                PrimaryActionButton("Fertigstellen", systemImage: "checkmark") { onFinish() }
            }
            PrimaryActionButton("Weiter trainieren", isProminent: false) { dismiss() }
            Button(isEmpty ? "Training verwerfen" : "Training verwerfen…") {
                isConfirmingDiscard = true
            }
            .font(.gravity(.subheadline, weight: .semibold))
            .foregroundStyle(GravityColor.Action.destructive)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .buttonStyle(.plain)
        }
    }
}

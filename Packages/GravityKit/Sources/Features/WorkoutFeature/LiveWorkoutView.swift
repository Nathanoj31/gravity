import DesignSystem
import Domain
import HealthService
import MusicService
import Persistence
import SwiftUI
import UIKit
import WorkoutSession

/// Live-Workout im Vollbild (requirements.md, Abschnitt 2.2).
///
/// Aufbau wie bei Bevel: oben groß die Dauer, darunter die Übungskarten und am Ende „Fertigstellen“.
/// Unten schwebt die Leiste mit dem aktuellen Satz bzw. der Pause und dem Puls; sie ist der einzige Haken für diesen Satz.
/// Nach dem Beenden folgt die Zusammenfassung (WO-20).
public struct LiveWorkoutView: View {
    private let session: WorkoutSessionController
    private let picker: ExercisePickerProvider
    private let exerciseRepository: any ExerciseRepository
    private let music: (any MusicControlling)?
    private let heartRate: (any HeartRateMonitoring)?
    private let onClose: @MainActor () -> Void

    @State private var summary: WorkoutSummary?
    @State private var isConfirmingFinish = false
    @State private var errorMessage: String?
    @AppStorage(WorkoutPreferences.keepsScreenAwakeKey) private var keepsScreenAwake = false

    public init(
        session: WorkoutSessionController,
        picker: ExercisePickerProvider,
        exerciseRepository: any ExerciseRepository,
        music: (any MusicControlling)? = nil,
        heartRate: (any HeartRateMonitoring)? = nil,
        onClose: @escaping @MainActor () -> Void
    ) {
        self.session = session
        self.picker = picker
        self.exerciseRepository = exerciseRepository
        self.music = music
        self.heartRate = heartRate
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let summary {
                    WorkoutSummaryView(summary: summary, onDone: onClose)
                } else if let editor = session.editor {
                    content(editor)
                } else {
                    PanelEmptyState("Kein laufendes Training", systemImage: "dumbbell", isFramed: false)
                }
            }
            .background(GravityColor.background)
        }
        .gravityTheme()
        .errorAlert($errorMessage)
        // Display im Training anlassen (Einstellungen › Training).
        .onAppear { UIApplication.shared.isIdleTimerDisabled = keepsScreenAwake }
        .onChange(of: keepsScreenAwake) { _, isOn in UIApplication.shared.isIdleTimerDisabled = isOn }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func content(_ editor: WorkoutEditor) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                LiveWorkoutHeader(
                    editor: editor,
                    onMinimize: onClose,
                    onFinish: { isConfirmingFinish = true }
                )
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.large)
                .background { HeroBackground() }

                VStack(spacing: GravitySpacing.medium) {
                    if let music {
                        MusicBar(music: music)
                    }
                    WorkoutExerciseList(editor: editor, picker: picker, exerciseRepository: exerciseRepository)
                        .environment(\.dockCompletesCurrentSet, session.restTimer == nil)
                    if !editor.exercises.isEmpty {
                        FinishWorkoutButton { isConfirmingFinish = true }
                            .padding(.top, GravitySpacing.large)
                    }
                }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xLarge)
            }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .floatingControlsInset()
        // Unter der Statusleiste dieselbe Farbe wie der Kopf, damit er nahtlos bis nach oben reicht.
        .background {
            VStack(spacing: 0) {
                GravityColor.hero.frame(height: 240)
                GravityColor.background
            }
            .ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CurrentSetDock(session: session, editor: editor, heartRate: heartRate?.latest) { isConfirmingFinish = true }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xSmall)
        }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Training fertigstellen?", isPresented: $isConfirmingFinish, titleVisibility: .visible) {
            // Ohne abgehakten Satz gäbe es nur ein leeres Training, das nirgends mitzählt.
            if !editor.workout.isEmptySession {
                Button("Fertigstellen und sichern") { finish() }
            }
            Button("Training verwerfen", role: .destructive) { discard() }
        } message: {
            Text(finishMessage(editor))
        }
    }

    private func finishMessage(_ editor: WorkoutEditor) -> String {
        let discardNote = editor.workout.isEmptySession
            ? String(localized: "Noch kein Satz abgehakt. Ein leeres Training zählt nicht und wird deshalb nicht gesichert.")
            : String(localized: "Beim Verwerfen werden alle Sätze dieses Trainings gelöscht.")
        guard let locker = editor.workout.lockerNumber else { return discardNote }
        return String(localized: "Dein Spind: \(locker)") + "\n\n" + discardNote
    }

    private func finish() {
        do {
            summary = try session.finish()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func discard() {
        do {
            try session.discard()
            onClose()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// „Fertigstellen“ am Ende der Liste wie Bevels Pille: Akzent nur als Schrift auf getönter Fläche,
/// weit weg von den Knöpfen, die man im Satz oft drückt.
private struct FinishWorkoutButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Label("Fertigstellen", systemImage: "flag.checkered")
                .font(.headline)
                .foregroundStyle(GravityColor.Action.primary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(GravityColor.Action.primary.opacity(0.16), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Training fertigstellen")
    }
}

import DesignSystem
import Domain
import MusicService
import Persistence
import SwiftUI
import UIKit
import WorkoutSession

/// Live-Workout im Vollbild (requirements.md, Abschnitt 2.2): Kopf mit Dauer und Spindnummer,
/// Pausentimer, Übungen Satz für Satz. Nach dem Beenden folgt die Zusammenfassung (WO-20).
public struct LiveWorkoutView: View {
    private let session: WorkoutSessionController
    private let picker: ExercisePickerProvider
    private let exerciseRepository: any ExerciseRepository
    private let music: (any MusicControlling)?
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
        onClose: @escaping @MainActor () -> Void
    ) {
        self.session = session
        self.picker = picker
        self.exerciseRepository = exerciseRepository
        self.music = music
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
                    ContentUnavailableView("Kein laufendes Training", systemImage: "dumbbell")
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
            VStack(spacing: GravitySpacing.medium) {
                LiveWorkoutHeader(editor: editor)
                if let timer = session.restTimer {
                    RestTimerBanner(session: session, timer: timer)
                }
                if let music {
                    MusicBar(music: music)
                }
                WorkoutExerciseList(editor: editor, picker: picker, exerciseRepository: exerciseRepository)
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Training")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Minimieren", systemImage: "chevron.down", action: onClose)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Beenden") { isConfirmingFinish = true }
            }
        }
        .confirmationDialog("Training beenden?", isPresented: $isConfirmingFinish, titleVisibility: .visible) {
            Button("Beenden und sichern") { finish() }
            Button("Training verwerfen", role: .destructive) { discard() }
        } message: {
            Text(finishMessage(editor))
        }
    }

    private func finishMessage(_ editor: WorkoutEditor) -> String {
        let discardNote = String(localized: "Beim Verwerfen werden alle Sätze dieses Trainings gelöscht.")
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

/// Dauer, Spindnummer (WO-02) und bisherige Kennzahlen.
struct LiveWorkoutHeader: View {
    let editor: WorkoutEditor
    @State private var isEditingLocker = false
    @State private var isEditingPartner = false
    @State private var partnerText = ""

    var body: some View {
        let totals = editor.workout.totals
        HStack(spacing: GravitySpacing.medium) {
            metric(title: "Dauer") {
                Text(editor.workout.startedAt, style: .timer)
            }
            metric(title: "Sätze") {
                Text("\(totals.workingSets)")
            }
            metric(title: "Volumen") {
                Text(GravityFormat.volume(totals.volume))
            }
            Spacer(minLength: 0)
            Button {
                partnerText = editor.partnerName ?? ""
                isEditingPartner = true
            } label: {
                Image(systemName: editor.partnerName == nil ? "person.badge.plus" : "person.2.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(GravitySpacing.xSmall)
                    .background(GravityColor.surfaceElevated, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(editor.partnerName.map { "Trainingspartner \($0)" } ?? "Trainingspartner hinzufügen"))
            Button {
                isEditingLocker = true
            } label: {
                Label(editor.workout.lockerNumber ?? "Spind", systemImage: "lock.fill")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    // Nummer immer in einer Zeile; die Kennzahlen links geben Platz ab.
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, GravitySpacing.small)
                    .padding(.vertical, GravitySpacing.xSmall)
                    .background(GravityColor.surfaceElevated, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Spindnummer \(editor.workout.lockerNumber ?? "eintragen")"))
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .sheet(isPresented: $isEditingLocker) {
            LockerEditSheet(editor: editor)
        }
        .alert("Trainingspartner", isPresented: $isEditingPartner) {
            TextField("Name", text: $partnerText)
            Button("Abbrechen", role: .cancel) {}
            if editor.partnerName != nil {
                Button("Partner entfernen", role: .destructive) { editor.setPartner(nil) }
            }
            Button("Sichern") { editor.setPartner(partnerText) }
        } message: {
            Text("Jeder Satz bekommt eine zweite Zeile für deinen Partner. Seine Werte zählen nicht in deine Statistik.")
        }
    }

    private func metric<Value: View>(title: String, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(GravityColor.textSecondary)
            value()
                .font(.headline.monospacedDigit())
                .foregroundStyle(GravityColor.textPrimary)
        }
    }
}

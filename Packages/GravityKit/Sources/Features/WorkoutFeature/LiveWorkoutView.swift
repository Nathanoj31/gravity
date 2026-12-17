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
/// Unten schwebt die Leiste mit dem aktuellen Satz bzw. der Pause und dem Puls. Abgehakt wird in der Satzzeile.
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
    /// Der große Kopf ist weggescrollt: Oben steht dann die kleine Leiste mit Zeit und Musik.
    @State private var isHeaderHidden = false
    /// Ob der Finger gerade scrollt: Nur ein echtes Herunterziehen minimiert, kein Zurückfedern.
    @State private var isDragging = false
    /// Verhindert, dass ein langes Herunterziehen das Training mehrfach minimiert.
    @State private var didPullToMinimize = false
    @State private var errorMessage: String?
    @State private var pullHaptic = 0
    @AppStorage(WorkoutPreferences.keepsScreenAwakeKey) private var keepsScreenAwake = false
    @AppStorage(WorkoutPreferences.opensInputAfterRestKey) private var opensInputAfterRest = true
    @Environment(\.scenePhase) private var scenePhase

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
                    WorkoutSummaryView(summary: summary, activeEnergy: heartRate?.activeEnergy, onDone: onClose)
                } else if let editor = session.editor {
                    // Das Vollbild fährt sofort hoch; die Übungskarten folgen im nächsten Frame.
                    SkeletonGate(.cards) {
                        content(editor)
                    }
                    .toolbar(.hidden, for: .navigationBar)
                } else {
                    PanelEmptyState("Kein laufendes Training", systemImage: "dumbbell", isFramed: false)
                }
            }
            .screenBackground(.plain)
        }
        .gravityTheme()
        .errorAlert($errorMessage)
        // Display im Training anlassen (Einstellungen › Training).
        .onAppear { UIApplication.shared.isIdleTimerDisabled = keepsScreenAwake }
        .onChange(of: keepsScreenAwake) { _, isOn in UIApplication.shared.isIdleTimerDisabled = isOn }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .gravityHaptic(.selection, trigger: pullHaptic)
    }

    private func content(_ editor: WorkoutEditor) -> some View {
        ScrollViewReader { proxy in
            scrollContent(editor)
                // Nach dem Haken rückt der nächste Satz ins Bild, im Supersatz die nächste Übung der Gruppe.
                .onChange(of: editor.completedSetCount) {
                    guard let target = editor.nextSetAfterCompletion() else { return }
                    withAnimation(.snappy(duration: 0.45)) {
                        proxy.scrollTo(SetRowID.make(entry: target.entryID, order: target.order), anchor: UnitPoint(x: 0.5, y: 0.35))
                    }
                }
        }
        .overlay(alignment: .top) { compactBar(editor) }
        .animation(.snappy(duration: 0.25), value: isHeaderHidden)
        .overlay(alignment: .bottom) {
            UndoBar(editor: editor)
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.small)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LiveSetDock(session: session, editor: editor, heartRate: heartRate) { isConfirmingFinish = true }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xSmall)
        }
        .toolbar(.hidden, for: .navigationBar)
        // Letzter Satz abgehakt: keine Pause, sondern gleich „Training beenden“ vorschlagen. Kurz warten,
        // damit der grüne Haken zu sehen ist und ein offenes Eingabe-Blatt zu ist.
        .task(id: editor.allSetsDoneCount) {
            guard editor.allSetsDoneCount > 0 else { return }
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled, editor.isEverythingDone else { return }
            isConfirmingFinish = true
        }
        // Pause vorbei oder übersprungen: Eingabe für den nächsten Satz mit Vorschlag öffnen (Variante 3A).
        .onChange(of: session.restEndedCount) {
            guard opensInputAfterRest, scenePhase == .active, !isConfirmingFinish else { return }
            editor.requestInputForNextSet()
        }
        .sheet(isPresented: $isConfirmingFinish) {
            FinishWorkoutSheet(editor: editor) {
                isConfirmingFinish = false
                finish()
            } onDiscard: {
                isConfirmingFinish = false
                discard()
            }
        }
    }

    /// Kleine Leiste mit Zeit und Musik, sobald der große Kopf weggescrollt ist.
    @ViewBuilder
    private func compactBar(_ editor: WorkoutEditor) -> some View {
        if isHeaderHidden {
            CompactWorkoutBar(editor: editor, music: music)
                // Auf der kleinen Leiste nach unten wischen minimiert wie der Pfeil oben rechts.
                .simultaneousGesture(
                    DragGesture(minimumDistance: 20).onEnded { value in
                        if PullToMinimize.isSwipeDown(value.translation) { minimize() }
                    }
                )
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func scrollContent(_ editor: WorkoutEditor) -> some View {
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
        // Ganz oben weiter nach unten ziehen minimiert das Training wie der Pfeil oben rechts.
        .onScrollPhaseChange { _, phase in
            isDragging = phase == .interacting
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            -(geometry.contentOffset.y + geometry.contentInsets.top)
        } action: { _, pull in
            if pull < PullToMinimize.resetDistance { didPullToMinimize = false }
            guard isDragging, !didPullToMinimize, pull > PullToMinimize.triggerDistance else { return }
            didPullToMinimize = true
            minimize()
        }
        // Ab hier ist die große Dauer aus dem Bild (Variante 1A).
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 110
        } action: { _, isHidden in
            isHeaderHidden = isHidden
        }
        .scrollDismissesKeyboard(.interactively)
        .floatingControlsInset()
        // Nur der Hintergrund der Seite: Den Kopf färbt `HeroBackground`, der mitscrollt und nach oben
        // bis unter die Statusleiste reicht. Ein fester heller Streifen hier lag sonst als Kasten hinter
        // der Musikleiste.
        .background(GravityColor.background.ignoresSafeArea())
    }

    private func minimize() {
        pullHaptic += 1
        onClose()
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

/// Schwellen für „nach unten wischen = minimieren“ (Ideenliste 15.12.2026, Punkt 1).
enum PullToMinimize {
    /// So weit muss man ganz oben über den Rand hinaus ziehen. Groß genug, damit normales Scrollen nach oben
    /// mit Schwung nicht auslöst (das ist kein Ziehen mit dem Finger).
    static let triggerDistance: CGFloat = 90
    /// Erst wenn die Liste wieder fast oben anliegt, darf erneut ausgelöst werden.
    static let resetDistance: CGFloat = 10

    /// Wisch auf der kleinen Leiste: deutlich nach unten und mehr senkrecht als waagrecht.
    static func isSwipeDown(_ translation: CGSize) -> Bool {
        translation.height > 40 && translation.height > abs(translation.width) * 1.5
    }
}

/// Liest den Puls erst hier, damit ein neuer Pulswert (alle paar Sekunden von der Watch) nur die Satzleiste
/// neu zeichnet und nicht das ganze Training mit allen Übungskarten.
private struct LiveSetDock: View {
    let session: WorkoutSessionController
    let editor: WorkoutEditor
    let heartRate: (any HeartRateMonitoring)?
    let onFinish: @MainActor () -> Void

    var body: some View {
        CurrentSetDock(session: session, editor: editor, heartRate: heartRate?.latest, onFinish: onFinish)
    }
}

/// „Fertigstellen“ am Ende der Liste wie Bevels Pille: Akzent nur als Schrift auf getönter Fläche,
/// weit weg von den Knöpfen, die man im Satz oft drückt.
private struct FinishWorkoutButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Label("Fertigstellen", systemImage: "flag.checkered")
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.Action.primary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(GravityColor.Action.primary.opacity(0.16), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Training fertigstellen")
    }
}

/// „Satz gelöscht · Rückgängig“ über der Satzleiste, ein paar Sekunden lang nach Abhaken, Löschen oder Entfernen.
private struct UndoBar: View {
    let editor: WorkoutEditor

    /// So lange bleibt die Leiste stehen.
    static let duration: Duration = .seconds(5)

    var body: some View {
        ZStack {
            if let pending = editor.pendingUndo {
                HStack(spacing: GravitySpacing.small) {
                    Text(pending.message)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: GravitySpacing.xSmall)
                    Button {
                        withAnimation(.snappy) { editor.undo() }
                    } label: {
                        Label("Rückgängig", systemImage: "arrow.uturn.backward")
                            .font(.gravity(.subheadline, weight: .bold))
                            .foregroundStyle(GravityColor.textPrimary)
                            .padding(.horizontal, GravitySpacing.small)
                            .frame(minHeight: 36)
                            .outlineBackground(.capsule)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, GravitySpacing.medium)
                .padding(.trailing, GravitySpacing.xSmall)
                .padding(.vertical, GravitySpacing.xSmall)
                .background(GravityColor.surface, in: .capsule)
                .overlay(Capsule().strokeBorder(GravityColor.hairline, lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: pending.id) {
                    try? await Task.sleep(for: Self.duration)
                    guard !Task.isCancelled else { return }
                    withAnimation(.snappy) { editor.dismissUndo(pending.id) }
                }
            }
        }
        .animation(.snappy, value: editor.pendingUndo?.id)
    }
}

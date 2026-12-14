import Domain
import Foundation
import NotificationService
import Observation
import Persistence
import ProgressionEngine

/// Zustand des laufenden Trainings (architecture.md, Abschnitt 4).
///
/// - Das `Workout` existiert ab dem Start in der Datenbank; jede Änderung wird sofort gespeichert.
/// - Nach Absturz oder Neustart nimmt `resume()` das offene Training wieder auf (WO-22).
/// - Der Pausentimer speichert nur sein Endzeitpunkt-Datum und meldet das Ende per Mitteilung,
///   auch im Hintergrund (WO-11).
@MainActor
@Observable
public final class WorkoutSessionController {
    public private(set) var editor: WorkoutEditor?
    public private(set) var restTimer: RestTimer?
    /// Zählt beendete Pausen, damit die Oberfläche Haptik auslösen kann (WO-19).
    public private(set) var restFinishedCount = 0
    /// Zählt Pausen, die abgelaufen sind oder übersprungen wurden. Danach öffnet die Oberfläche auf Wunsch
    /// die Eingabe für den nächsten Satz. Rückgängig gemachte Haken zählen nicht.
    public private(set) var restEndedCount = 0
    /// Smarte Pausen nach Übungsart und Satztyp (WO-12).
    public var restPolicy = SmartRestPolicy()
    /// Voreinstellungen aus den Einstellungen (SE-03).
    public private(set) var trainingSettings = TrainingSettings()

    private let workouts: any WorkoutRepository
    private let bodyMeasurements: any BodyMeasurementRepository
    private let notifications: any NotificationScheduling
    private let restStore: any RestTimerStore
    /// Schalter aus den Einstellungen, z. B. automatische Aufwärmsätze.
    private let preferences: UserDefaults
    private let now: @MainActor () -> Date
    @ObservationIgnored private var restTask: Task<Void, Never>?

    public init(
        workouts: any WorkoutRepository,
        bodyMeasurements: any BodyMeasurementRepository,
        notifications: any NotificationScheduling,
        restStore: any RestTimerStore,
        preferences: UserDefaults = .standard,
        now: @escaping @MainActor () -> Date = { .now }
    ) {
        self.workouts = workouts
        self.bodyMeasurements = bodyMeasurements
        self.notifications = notifications
        self.restStore = restStore
        self.preferences = preferences
        self.now = now
    }

    public var isActive: Bool {
        editor != nil
    }

    // MARK: Ablauf

    /// Nimmt ein offenes Training samt Pausentimer wieder auf (WO-22).
    public func resume() {
        guard editor == nil, let workout = try? workouts.activeWorkout() else { return }
        attach(workout)

        if let stored = restStore.load(), stored.workoutID == workout.id, !stored.timer.isFinished(at: now()) {
            restTimer = stored.timer
            scheduleRestEndTask()
        } else {
            restStore.save(nil)
        }
    }

    /// Startet ein Training (WO-01) mit optionaler Spindnummer (WO-02), frei oder aus Plan bzw. Vorlage (PL-01, PL-04).
    @discardableResult
    public func start(lockerNumber: String?, blueprint: WorkoutBlueprint? = nil) throws -> WorkoutEditor {
        if let editor { return editor }
        let workout = try workouts.startWorkout(at: now(), source: .live, lockerNumber: lockerNumber)
        Task { await notifications.requestAuthorization() }
        let editor = attach(workout)
        if let blueprint {
            editor.apply(blueprint)
        }
        editor.addAutomaticWarmups(to: editor.exercises)
        return editor
    }

    /// Beendet das Training und liefert die Zusammenfassung (WO-20).
    public func finish() throws -> WorkoutSummary? {
        guard let workout = editor?.workout else { return nil }
        // Nicht gemachte Aufwärmsätze sind nur Vorschläge und bleiben nicht im Verlauf stehen.
        editor?.removeOpenWarmups()
        try workouts.finish(workout, at: now())
        detach()
        return WorkoutSummary(workout: workout)
    }

    /// Verwirft das laufende Training samt aller Sätze.
    public func discard() throws {
        guard let workout = editor?.workout else { return }
        detach()
        try workouts.delete(workout)
    }

    // MARK: Pausentimer (WO-11, WO-12)

    public func startRest(seconds: Int) {
        guard let workout = editor?.workout else { return }
        let timer = RestTimer(startedAt: now(), duration: TimeInterval(seconds))
        restTimer = timer
        restStore.save(StoredRestTimer(workoutID: workout.id, timer: timer))
        notifications.scheduleRestEnd(at: timer.endsAt, nextExercise: editor?.currentExercise?.exercise?.name)
        scheduleRestEndTask()
    }

    /// Verlängert oder verkürzt die laufende Pause, z. B. um ±15 s.
    public func adjustRest(by seconds: TimeInterval) {
        guard let timer = restTimer, let workout = editor?.workout else { return }
        let adjusted = timer.adjusted(by: seconds, now: now())
        restTimer = adjusted
        restStore.save(StoredRestTimer(workoutID: workout.id, timer: adjusted))
        notifications.scheduleRestEnd(at: adjusted.endsAt, nextExercise: editor?.currentExercise?.exercise?.name)
        scheduleRestEndTask()
    }

    public func skipRest() {
        let wasResting = restTimer != nil
        clearRest()
        if wasResting {
            restEndedCount += 1
        }
    }

    /// Übernimmt geänderte Einstellungen, auch für ein laufendes Training (SE-03).
    public func apply(_ settings: TrainingSettings) {
        trainingSettings = settings
        restPolicy = settings.restPolicy
        editor?.trainingSettings = settings
    }

    /// Hakt den nächsten offenen Satz der aktuellen Übung ab, z. B. aus der Live Activity (SY-02).
    /// Die Pause startet danach wie beim Abhaken in der App.
    public func completeNextSet() {
        guard let editor, let entry = editor.currentExercise,
              let group = entry.setGroups.first(where: { !$0.isCompleted })
        else { return }
        editor.toggleCompletion(of: group, in: entry)
    }

    // MARK: Intern

    @discardableResult
    private func attach(_ workout: Workout) -> WorkoutEditor {
        let editor = WorkoutEditor(workout: workout, mode: .live, workouts: workouts, bodyMeasurements: bodyMeasurements)
        editor.trainingSettings = trainingSettings
        editor.addsWarmupsAutomatically = WorkoutPreferences.addsWarmups(in: preferences)
        editor.onGroupCompleted = { [weak self, weak editor] entry, group in
            guard let self, let editor else { return }
            // Nach dem letzten Satz keine Pause mehr: Die Oberfläche schlägt stattdessen das Beenden vor.
            guard !editor.isEverythingDone else { return }
            if let seconds = editor.restSeconds(after: group, in: entry, policy: restPolicy) {
                startRest(seconds: seconds)
            }
        }
        editor.onUndoCompletion = { [weak self] in
            self?.clearRest()
        }
        self.editor = editor
        return editor
    }

    private func detach() {
        clearRest()
        editor?.onGroupCompleted = nil
        editor?.onUndoCompletion = nil
        editor = nil
    }

    private func clearRest() {
        restTask?.cancel()
        restTask = nil
        restTimer = nil
        restStore.save(nil)
        notifications.cancelRestEnd()
    }

    /// Meldet das Pausenende in der App (Haptik). Im Hintergrund übernimmt die Mitteilung.
    private func scheduleRestEndTask() {
        restTask?.cancel()
        guard let timer = restTimer else { return }
        let delay = timer.remaining(at: now())
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.restDidFinish()
        }
    }

    private func restDidFinish() {
        guard let timer = restTimer, timer.isFinished(at: now().addingTimeInterval(0.5)) else {
            scheduleRestEndTask()
            return
        }
        restTask = nil
        restTimer = nil
        restStore.save(nil)
        restFinishedCount += 1
        restEndedCount += 1
    }
}

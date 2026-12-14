import Domain
import Foundation
import Observation
import Persistence
import ProgressionEngine

/// Bearbeitet die Übungen und Sätze eines Trainings, live im Gym oder nachträglich (WO-03 bis WO-10, WO-21).
///
/// Jede Änderung wird sofort gespeichert (NF-02). Pausentimer und Mitteilungen gehören nicht hierher,
/// sondern zum `WorkoutSessionController`, der sich über `onGroupCompleted` einklinkt.
@MainActor
@Observable
public final class WorkoutEditor {
    public enum Mode: Sendable {
        /// Laufendes Training: Sätze bekommen beim Abhaken die aktuelle Uhrzeit.
        case live
        /// Nachgetragenes oder abgeschlossenes Training (WO-21).
        case past
    }

    public let workout: Workout
    public let mode: Mode
    /// Fehlermeldung für die Oberfläche, z. B. wenn das Speichern scheitert.
    public var errorMessage: String?
    /// Zählt abgehakte Sätze, damit die Oberfläche Haptik auslösen kann (WO-19).
    public private(set) var completedSetCount = 0
    /// Zählt, wie oft der letzte offene Arbeitssatz abgehakt wurde. Die Oberfläche schlägt dann
    /// „Training beenden“ vor; eine Pause startet in dem Fall nicht mehr.
    public private(set) var allSetsDoneCount = 0
    /// Bitte an die Oberfläche, das Eingabe-Blatt eines Satzes zu öffnen, z. B. nach der Pause.
    public private(set) var inputRequest: SetInputRequest?
    /// Ändert sich bei jeder Änderung, damit Ansichten zuverlässig neu zeichnen.
    public private(set) var revision = 0
    /// Stange und Scheiben für den Plattenrechner (SE-03).
    @ObservationIgnored public var trainingSettings = TrainingSettings() {
        didSet { availableWeightsCache = [:] }
    }
    /// Letzte rückgängig machbare Aktion (Abhaken, Satz löschen, Übung entfernen). Die Oberfläche zeigt dazu
    /// ein paar Sekunden lang „Rückgängig“.
    public internal(set) var pendingUndo: PendingUndo?
    /// Legt bei der ersten Übung je Muskel 1–2 Aufwärmsätze an (WO-15). Der `WorkoutSessionController`
    /// setzt den Schalter aus `WorkoutPreferences.addsWarmupsKey`.
    @ObservationIgnored public var addsWarmupsAutomatically = false
    /// Übungen, bei denen der Progressions-Vorschlag weggetippt wurde. Gilt nur für dieses Training.
    public internal(set) var declinedProgressionOffers: Set<UUID> = []

    let workouts: any WorkoutRepository
    private let bodyMeasurements: any BodyMeasurementRepository
    @ObservationIgnored private var lastTimeCache: [UUID: LastPerformance] = [:]
    @ObservationIgnored private var anyDeviceCache: [UUID: LastPerformance] = [:]
    /// Arbeitssätze früherer Einheiten je Übung und Gerät. Der Verlauf ändert sich während des Trainings nicht,
    /// die Karten zeichnen aber nach jedem Tipp neu: ohne Cache liefe jedes Mal der ganze Übungsverlauf durch.
    @ObservationIgnored var recentResultsCache: [String: [[WorkingSetResult]]] = [:]
    /// Aktive Schmerznotizen, einmal je Änderung geladen statt einmal je Karte und Neuzeichnen.
    @ObservationIgnored var painNotesCache: (revision: Int, notes: [PainNote])?
    /// Gewichte je Übung und Gerät. Scheiben-Kombinationen sind teuer und ändern sich im Training kaum.
    @ObservationIgnored var availableWeightsCache: [String: AvailableWeights] = [:]
    /// Wird nach jedem abgehakten Satz aufgerufen (z. B. um die Pause zu starten).
    @ObservationIgnored var onGroupCompleted: (@MainActor (WorkoutExercise, SetGroup) -> Void)?
    /// Übung des zuletzt abgehakten Satzes, für das Weiterscrollen im Supersatz.
    @ObservationIgnored var lastCompletedEntryID: UUID?
    /// Wird aufgerufen, wenn ein Haken rückgängig gemacht wird (z. B. um die Pause zu beenden).
    @ObservationIgnored var onUndoCompletion: (@MainActor () -> Void)?

    public init(
        workout: Workout,
        mode: Mode,
        workouts: any WorkoutRepository,
        bodyMeasurements: any BodyMeasurementRepository
    ) {
        self.workout = workout
        self.mode = mode
        self.workouts = workouts
        self.bodyMeasurements = bodyMeasurements
    }

    public var exercises: [WorkoutExercise] {
        _ = revision
        return workout.orderedExercises
    }

    /// Die Übung, an der gerade gearbeitet wird: die erste mit offenem Satz.
    public var currentExercise: WorkoutExercise? {
        exercises.first { entry in entry.setGroups.contains { !$0.isCompleted } } ?? exercises.last
    }

    // MARK: Übungen

    /// Fügt eine Übung hinzu. Gerät und Satzanzahl kommen vom letzten Mal (WO-06, EX-05).
    public func add(_ exercise: Exercise) {
        perform {
            let entry = try workouts.addExercise(exercise, variant: recentVariant(of: exercise), to: workout)
            let groupCount = max(lastPerformance(for: entry).groups.count, 1)
            for _ in 0..<groupCount {
                try workouts.addSet(to: entry, type: .working, sides: sides(for: exercise))
            }
            // Griff und Band vom letzten Mal, angelegte Weste (CA-04, CA-06, CA-07).
            carryTechnique(to: entry.sets ?? [], in: entry)
            try workouts.save()
        }
        if let added = exercises.last, added.exercise?.id == exercise.id {
            addAutomaticWarmups(to: [added])
        }
    }

    public func remove(_ entry: WorkoutExercise) {
        let snapshot = RemovedExercise(entry)
        perform { try workouts.remove(entry) }
        offerUndo(String(localized: "\(snapshot.name) entfernt")) { editor in
            editor.restore(snapshot)
        }
    }

    /// Verschiebt eine Übung um `offset` Plätze nach oben (negativ) oder unten.
    public func move(_ entry: WorkoutExercise, by offset: Int) {
        guard let index = exercises.firstIndex(where: { $0.id == entry.id }) else { return }
        perform { try workouts.move(entry, to: index + offset) }
    }

    /// Zieht eine Übung im laufenden Training vor `target`, z. B. weil ihr Gerät gerade frei ist.
    /// Ein Supersatz, aus dem sie kommt oder in den sie fällt, wird dabei sauber gelöst.
    public func move(_ entry: WorkoutExercise, before target: WorkoutExercise) {
        guard entry.id != target.id else { return }
        perform {
            entry.supersetGroup = nil
            let ordered = exercises.filter { $0.id != entry.id }
            let index = ordered.firstIndex { $0.id == target.id } ?? ordered.count
            // Mitten in einen Supersatz einsortiert: davor einsortieren statt die Gruppe zu zerreißen.
            let insertion = supersetStart(at: index, in: ordered)
            try workouts.move(entry, to: insertion)
            normalizeSupersets()
            try workouts.save()
        }
    }

    /// Schiebt eine Übung ans Ende der Liste (Drag auf „Übung hinzufügen“ bzw. ans Listenende).
    public func moveToEnd(_ entry: WorkoutExercise) {
        perform {
            entry.supersetGroup = nil
            try workouts.move(entry, to: exercises.count)
            normalizeSupersets()
            try workouts.save()
        }
    }

    /// Wechselt das Gerät (EX-05). „Letztes Mal“-Werte gelten danach für das neue Gerät.
    public func changeVariant(of entry: WorkoutExercise, to variant: ExerciseVariant?) {
        perform {
            entry.variant = variant
            lastTimeCache[entry.id] = nil
            try workouts.save()
        }
    }

    // MARK: Supersätze

    /// Verbindet die Übung mit der nächsten zu einem Supersatz bzw. löst die Verbindung (WO-07).
    public func toggleSuperset(_ entry: WorkoutExercise) {
        let ordered = exercises
        guard let index = ordered.firstIndex(where: { $0.id == entry.id }), index + 1 < ordered.count else { return }
        let next = ordered[index + 1]
        perform {
            if let group = entry.supersetGroup, next.supersetGroup == group {
                next.supersetGroup = nil
                normalizeSupersets()
            } else {
                let group = entry.supersetGroup ?? next.supersetGroup ?? (ordered.compactMap(\.supersetGroup).max() ?? 0) + 1
                entry.supersetGroup = group
                next.supersetGroup = group
            }
            try workouts.save()
        }
    }

    /// Supersatz per Drag (WO-07): Legt `dragged` direkt hinter `target` und verbindet beide.
    /// Gehört `target` schon zu einem Supersatz, kommt `dragged` ans Ende dieser Gruppe (Tri- oder Riesensatz).
    public func joinSuperset(_ dragged: WorkoutExercise, with target: WorkoutExercise) {
        guard dragged.id != target.id else { return }
        perform {
            dragged.supersetGroup = nil
            let ordered = exercises.filter { $0.id != dragged.id }
            guard let targetIndex = ordered.firstIndex(where: { $0.id == target.id }) else { return }
            let group = target.supersetGroup ?? (ordered.compactMap(\.supersetGroup).max() ?? 0) + 1
            target.supersetGroup = group
            var end = targetIndex
            while end + 1 < ordered.count, ordered[end + 1].supersetGroup == group {
                end += 1
            }
            try workouts.move(dragged, to: end + 1)
            dragged.supersetGroup = group
            normalizeSupersets()
            try workouts.save()
        }
    }

    /// Ob nach dieser Übung direkt die nächste im Supersatz folgt.
    public func continuesSuperset(_ entry: WorkoutExercise) -> Bool {
        let ordered = exercises
        guard let group = entry.supersetGroup,
              let index = ordered.firstIndex(where: { $0.id == entry.id }),
              index + 1 < ordered.count else { return false }
        return ordered[index + 1].supersetGroup == group
    }

    /// Ob die Übung mit der vorherigen im Supersatz verbunden ist.
    public func isLinkedToPrevious(_ entry: WorkoutExercise) -> Bool {
        let ordered = exercises
        guard let group = entry.supersetGroup,
              let index = ordered.firstIndex(where: { $0.id == entry.id }), index > 0 else { return false }
        return ordered[index - 1].supersetGroup == group
    }

    /// Erster Platz der Supersatz-Gruppe, in die `index` fallen würde, sonst `index` selbst.
    private func supersetStart(at index: Int, in ordered: [WorkoutExercise]) -> Int {
        guard index > 0, index < ordered.count, let group = ordered[index].supersetGroup,
              ordered[index - 1].supersetGroup == group else { return index }
        var start = index
        while start > 0, ordered[start - 1].supersetGroup == group {
            start -= 1
        }
        return start
    }

    /// Entfernt Supersatz-Nummern, die nur noch eine Übung haben.
    func normalizeSupersets() {
        let ordered = workout.orderedExercises
        for (index, entry) in ordered.enumerated() where entry.supersetGroup != nil {
            let previous = index > 0 ? ordered[index - 1].supersetGroup : nil
            let next = index + 1 < ordered.count ? ordered[index + 1].supersetGroup : nil
            if previous != entry.supersetGroup && next != entry.supersetGroup {
                entry.supersetGroup = nil
            }
        }
    }

    // MARK: Gemeinsame Helfer

    func perform(_ action: () throws -> Void) {
        do {
            try action()
            // Neue Satzgruppen bekommen im Partner-Modus sofort ihren Partnersatz (WO-17).
            try addMissingPartnerSets()
        } catch {
            errorMessage = String(localized: "Änderung konnte nicht gespeichert werden: \(error.localizedDescription)")
        }
        revision += 1
    }

    func sides(for exercise: Exercise?) -> [SetSide] {
        exercise?.isUnilateral == true ? [.left, .right] : [.both]
    }

    /// Gerät der letzten Ausführung, damit es beim nächsten Mal vorausgewählt ist.
    func recentVariant(of exercise: Exercise) -> ExerciseVariant? {
        let latest = (exercise.workoutExercises ?? [])
            .filter { $0.workout?.id != workout.id }
            .max { ($0.workout?.startedAt ?? .distantPast) < ($1.workout?.startedAt ?? .distantPast) }
        guard let variant = latest?.variant, !variant.isArchived else { return nil }
        return variant
    }

    func markCompleted(_ group: SetGroup, in entry: WorkoutExercise) {
        lastCompletedEntryID = entry.id
        completedSetCount += 1
        if mode == .live, isEverythingDone {
            allSetsDoneCount += 1
        }
        onGroupCompleted?(entry, group)
    }

    /// Öffnet die Eingabe für den Satz, der als Nächstes dran ist (Variante 3A).
    public func requestInputForNextSet() {
        guard mode == .live, !isEverythingDone, let target = nextSetAfterCompletion() else { return }
        inputRequest = SetInputRequest(entryID: target.entryID, order: target.order)
    }

    /// Ob alle Arbeitssätze aller Übungen abgehakt sind. Offene Aufwärmsätze zählen nicht:
    /// Sie fallen beim Beenden ohnehin weg.
    public var isEverythingDone: Bool {
        let all = exercises
        return !all.isEmpty && all.allSatisfy { entry in
            entry.setGroups.allSatisfy { $0.isCompleted || $0.type == .warmup }
        }
    }

    func clearCachedPerformance(for entry: WorkoutExercise) {
        lastTimeCache[entry.id] = nil
        anyDeviceCache[entry.id] = nil
    }

    func cachedLastPerformance(for entry: WorkoutExercise, compute: () -> LastPerformance) -> LastPerformance {
        if let cached = lastTimeCache[entry.id] { return cached }
        let value = compute()
        lastTimeCache[entry.id] = value
        return value
    }

    func cachedAnyDevicePerformance(for entry: WorkoutExercise, compute: () -> LastPerformance) -> LastPerformance {
        if let cached = anyDeviceCache[entry.id] { return cached }
        let value = compute()
        anyDeviceCache[entry.id] = value
        return value
    }

    var bodyweightRepository: any BodyMeasurementRepository {
        bodyMeasurements
    }
}

/// Welcher Satz sein Eingabe-Blatt öffnen soll. Jede Bitte hat eine eigene ID, damit dieselbe Satzzeile
/// auch zweimal hintereinander reagiert.
public struct SetInputRequest: Equatable, Sendable {
    public let id = UUID()
    public let entryID: UUID
    public let order: Int
}

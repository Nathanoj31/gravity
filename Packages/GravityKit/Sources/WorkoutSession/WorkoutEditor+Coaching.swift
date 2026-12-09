import Domain
import Foundation
import Persistence
import ProgressionEngine
import SwiftData

/// Zielwerte einer Übung im Training: aus dem Plan-Tag, sonst von der Übung.
public struct ExerciseTarget: Sendable {
    public var repRange: RepRange?
    public var targetRIR: Int?
    public var restSeconds: Int?
}

/// Hilfen im Training (WO-12 bis WO-18): Overload-Vorschlag, Aufwärmsätze, Kalibrierung,
/// „Gerät belegt“, Ersatzübung und Plattenrechner. Die Rechenregeln kommen aus der ProgressionEngine.
public extension WorkoutEditor {
    // MARK: Ziele

    /// Die passende Übung im Plan-Tag, aus dem das Training gestartet wurde.
    func plannedEntry(for entry: WorkoutExercise) -> PlanExercise? {
        guard let exerciseID = entry.exercise?.id else { return nil }
        return workout.planDay?.orderedExercises.first { $0.exercise?.id == exerciseID }
    }

    func target(for entry: WorkoutExercise) -> ExerciseTarget {
        if let planned = plannedEntry(for: entry) {
            return ExerciseTarget(
                repRange: planned.effectiveRepRange,
                targetRIR: planned.effectiveTargetRIR,
                restSeconds: planned.effectiveRestSeconds
            )
        }
        return ExerciseTarget(
            repRange: entry.exercise?.repRange,
            targetRIR: entry.exercise?.targetRIR,
            restSeconds: entry.exercise?.defaultRestSeconds
        )
    }

    // MARK: Progressive Overload (4.2, WO-18)

    /// Vorschlag aus den letzten Einheiten auf demselben Gerät. Nur für Gewicht × Wdh. mit Zielbereich.
    func overloadSuggestion(for entry: WorkoutExercise) -> OverloadSuggestion? {
        _ = revision
        guard let exercise = entry.exercise, exercise.kind == .weightReps,
              let range = target(for: entry).repRange else { return nil }
        return OverloadAdvisor().suggest(
            sessions: recentResults(for: entry, limit: 3),
            repRange: range,
            targetRIR: target(for: entry).targetRIR,
            weightStep: exercise.weightStep(for: entry.variant)
        )
    }

    /// Trägt den Vorschlag in alle offenen Arbeitssätze ein.
    func applyOverload(_ suggestion: OverloadSuggestion, to entry: WorkoutExercise) {
        perform {
            for group in entry.setGroups where !group.isCompleted && group.type != .warmup {
                for set in group.sets {
                    set.weight = suggestion.weight
                    set.reps = suggestion.reps
                }
            }
            try workouts.save()
        }
    }

    // MARK: Aufwärmen (4.5, WO-15)

    /// Ein bis zwei Aufwärmsätze aus dem geplanten Arbeitsgewicht: Grundübungen zwei, Isolationsübungen einer.
    func warmupSets(for entry: WorkoutExercise) -> [WarmupSet] {
        guard let exercise = entry.exercise, exercise.kind == .weightReps,
              let workingWeight = plannedWorkingWeight(for: entry), workingWeight > 0 else { return [] }
        let calculator = WarmupCalculator()
        let scheme = calculator.scheme(for: demand(of: entry))
        if let plates = plateCalculator(for: entry) {
            return calculator.sets(workingWeight: workingWeight, scheme: scheme, plates: plates)
        }
        return calculator.sets(workingWeight: workingWeight, scheme: scheme, weightStep: exercise.weightStep(for: entry.variant))
    }

    /// Fügt die Aufwärmsätze vor den Arbeitssätzen ein, sofern noch keine da sind.
    func addWarmups(to entry: WorkoutExercise) {
        let warmups = warmupSets(for: entry)
        guard !warmups.isEmpty, !entry.setGroups.contains(where: { $0.type == .warmup }) else { return }
        let firstOrder = entry.setGroups.first?.order ?? 0
        perform {
            for (index, warmup) in warmups.enumerated() {
                let sets = try workouts.insertSet(to: entry, type: .warmup, sides: sides(for: entry.exercise), at: firstOrder + index)
                for set in sets {
                    set.weight = warmup.weight
                    set.reps = warmup.reps
                }
            }
            try workouts.save()
        }
    }

    /// Legt automatisch Aufwärmsätze an, aber nur bei der ersten Übung je Muskel: Wer schon Bankdrücken
    /// gemacht hat, braucht vor Schrägbankdrücken kein zweites Aufwärmen (Einstellung „Aufwärmsätze vorschlagen“).
    ///
    /// - Parameter entries: Die Übungen, die infrage kommen (beim Start alle, danach nur neu hinzugefügte).
    ///   Übungen, deren Aufwärmsätze man gelöscht hat, bekommen so keine neuen.
    func addAutomaticWarmups(to entries: [WorkoutExercise]) {
        guard mode == .live, addsWarmupsAutomatically else { return }
        let candidates = Set(entries.map(\.id))
        var warmedUp: Set<MuscleGroup> = []
        for entry in exercises {
            let primary = entry.exercise?.muscles(.primary) ?? []
            let isFirstForMuscle = !primary.isEmpty && !primary.isSubset(of: warmedUp)
            warmedUp.formUnion(primary)
            guard candidates.contains(entry.id), isFirstForMuscle,
                  !entry.setGroups.contains(where: \.isCompleted) else { continue }
            addWarmups(to: entry)
        }
    }

    /// Entfernt Aufwärmsätze, die nicht gemacht wurden, z. B. beim Beenden des Trainings.
    func removeOpenWarmups() {
        let open = exercises.flatMap(\.setGroups)
            .filter { $0.type == .warmup && !$0.isCompleted }
            .flatMap(\.sets)
        guard !open.isEmpty else { return }
        perform { try workouts.delete(open) }
    }

    // MARK: Kalibrierung (4.6, WO-16)

    /// Ob für Übung und Gerät noch kein Verlauf existiert.
    func needsCalibration(_ entry: WorkoutExercise) -> Bool {
        entry.exercise?.kind == .weightReps && lastPerformance(for: entry).groups.isEmpty
    }

    /// Nächster Schritt nach dem zuletzt abgehakten Test-Satz mit RIR.
    func calibrationStep(for entry: WorkoutExercise) -> Calibration.Step? {
        _ = revision
        guard needsCalibration(entry), let exercise = entry.exercise else { return nil }
        let lastSet = entry.setGroups
            .filter { $0.isCompleted && $0.type != .warmup }
            .compactMap { $0.sets.first }
            .last
        guard let lastSet, let weight = lastSet.weight, let reps = lastSet.reps, lastSet.rir != nil else { return nil }
        return Calibration().next(
            after: WorkingSetResult(weight: weight, reps: reps, rir: lastSet.rir),
            weightStep: exercise.weightStep(for: entry.variant)
        )
    }

    // MARK: Gerät belegt und Ersatzübung (WO-13, WO-14)

    /// Schiebt die Übung ans Ende („Gerät belegt“).
    func postpone(_ entry: WorkoutExercise) {
        perform {
            entry.skippedBecauseBusy = true
            entry.supersetGroup = nil
            try workouts.move(entry, to: exercises.count)
            normalizeSupersets()
        }
    }

    /// Tauscht die Übung gegen eine Ersatzübung. Abgehakte Sätze bleiben, offene werden neu angelegt.
    func replace(_ entry: WorkoutExercise, with exercise: Exercise) {
        perform {
            let openGroups = entry.setGroups.filter { !$0.isCompleted }
            let types = openGroups.map(\.type)
            try workouts.delete(openGroups.flatMap(\.sets))
            entry.exercise = exercise
            entry.variant = recentVariant(of: exercise)
            clearCachedPerformance(for: entry)
            let newTypes: [SetType] = types.isEmpty ? [.working] : types
            for type in newTypes {
                try workouts.addSet(to: entry, type: type, sides: sides(for: exercise))
            }
            try workouts.save()
        }
    }

    /// Bester Arbeitssatz (höchstes Gewicht) der letzten Ausführung einer Übung, z. B. für die Ersatzübungs-Liste.
    func lastTopSet(of exercise: Exercise) -> SetValues? {
        let latest = (exercise.workoutExercises ?? [])
            .filter { $0.workout?.endedAt != nil && $0.workout?.id != workout.id }
            .max { ($0.workout?.startedAt ?? .distantPast) < ($1.workout?.startedAt ?? .distantPast) }
        return latest?.setGroups
            .filter { $0.isCompleted && $0.type != .warmup }
            .compactMap { group in group.sets.first { $0.participant == .user } }
            .filter { $0.weight != nil && $0.reps != nil }
            .max { ($0.weight ?? 0) < ($1.weight ?? 0) }
            .map { SetValues(weight: $0.weight, reps: $0.reps) }
    }

    // MARK: Platten (WO-05)

    /// Plattenrechner für Langhantel und plate-loaded Geräte, sonst `nil`.
    func plateCalculator(for entry: WorkoutExercise) -> PlateCalculator? {
        let equipment = equipment(of: entry)
        let isPlateLoaded = entry.variant?.isPlateLoaded == true || equipment == .barbell || equipment == .plateLoaded
        guard isPlateLoaded else { return nil }
        let defaultBar = equipment == .barbell ? trainingSettings.barWeight : 0
        return PlateCalculator(barWeight: entry.variant?.barWeight ?? defaultBar, inventory: trainingSettings.plateInventory)
    }

    // MARK: Pausen (WO-12)

    /// Smarte Pause nach einem abgehakten Satz oder `nil` für keine Pause.
    /// Schwere Sätze (Grundübung bis 5 Wdh., RIR 0, Versagen) bekommen einen Zuschlag, außer die Pause steht fest im Plan.
    func restSeconds(after group: SetGroup, in entry: WorkoutExercise, policy: SmartRestPolicy) -> Int? {
        let set = group.userSets.first
        return policy.restSeconds(
            after: group.type,
            demand: demand(of: entry),
            exerciseDefault: target(for: entry).restSeconds,
            continuesSuperset: continuesSuperset(entry),
            intensity: SetIntensity(reps: set?.reps, rir: set?.rir),
            isFixed: plannedEntry(for: entry)?.restSeconds != nil
        )
    }

    // MARK: Hilfen

    private func equipment(of entry: WorkoutExercise) -> Equipment {
        entry.variant?.equipment ?? entry.exercise?.equipment ?? .other
    }

    /// Grund- oder Isolationsübung, für Pausen und Aufwärmen.
    private func demand(of entry: WorkoutExercise) -> ExerciseDemand {
        guard let exercise = entry.exercise else { return .compound }
        return ExerciseDemand.classify(
            kind: exercise.kind,
            equipment: equipment(of: entry),
            primaryMuscles: Array(exercise.muscles(.primary))
        )
    }

    /// Arbeitsgewicht: Tagesziel mit gleichem Gewicht, sonst erster offener Arbeitssatz, sonst das letzte Mal.
    /// Ein vorgeschlagenes neues Gewicht zählt erst, wenn es übernommen ist (dann steht es im Satz).
    private func plannedWorkingWeight(for entry: WorkoutExercise) -> Double? {
        if let target = targetValues(for: entry)?.weight { return target }
        let working = entry.setGroups.filter { $0.type != .warmup }
        if let weight = working.compactMap({ $0.sets.first?.weight }).first { return weight }
        let lastTime = lastPerformance(for: entry)
        return lastTime.groups.indices.lazy.compactMap { lastTime.values(at: $0, side: .both)?.weight }.max()
    }

    /// Aktive Schmerznotizen, die einen Muskel dieser Übung betreffen (BO-06, WO-18).
    func activePainNotes(for entry: WorkoutExercise) -> [PainNote] {
        guard let exercise = entry.exercise, let context = exercise.modelContext else { return [] }
        let muscles = exercise.muscles(.primary).union(exercise.muscles(.secondary))
        guard !muscles.isEmpty else { return [] }
        return activePainNotes(in: context).filter { $0.affects(muscles) }
    }

    private func activePainNotes(in context: ModelContext) -> [PainNote] {
        if let cached = painNotesCache, cached.revision == revision { return cached.notes }
        let notes = (try? context.fetch(GravityQueries.activePainNotes)) ?? []
        painNotesCache = (revision, notes)
        return notes
    }

    /// Arbeitssätze der letzten Einheiten auf demselben Gerät, neueste zuerst.
    internal func recentResults(for entry: WorkoutExercise, limit: Int) -> [[WorkingSetResult]] {
        guard let exercise = entry.exercise else { return [] }
        let key = "\(entry.id)|\(exercise.id)|\(entry.variant?.id.uuidString ?? "-")"
        if let cached = recentResultsCache[key] { return Array(cached.prefix(limit)) }
        let sessions = (exercise.workoutExercises ?? [])
            .filter { other in
                guard let otherWorkout = other.workout, otherWorkout.endedAt != nil, otherWorkout.id != workout.id,
                      otherWorkout.startedAt < workout.startedAt else { return false }
                return other.variant?.id == entry.variant?.id
            }
            .sorted { ($0.workout?.startedAt ?? .distantPast) > ($1.workout?.startedAt ?? .distantPast) }
            .map { other in
                other.setGroups
                    .filter { $0.isCompleted && $0.type != .warmup }
                    .compactMap { group -> WorkingSetResult? in
                        guard let set = group.sets.first(where: { $0.participant == .user }),
                              let weight = set.weight, let reps = set.reps else { return nil }
                        return WorkingSetResult(weight: weight, reps: reps, rir: set.rir)
                    }
            }
            .filter { !$0.isEmpty }
        recentResultsCache[key] = sessions
        return Array(sessions.prefix(limit))
    }
}

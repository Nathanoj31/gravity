import Domain
import Foundation
import Persistence

/// Werte der letzten Ausführung, je Satzgruppe und Seite (WO-06).
public struct LastPerformance: Sendable {
    public let date: Date?
    public let groups: [[SetSide: SetValues]]

    public static let none = Self(date: nil, groups: [])

    public func values(at index: Int, side: SetSide) -> SetValues? {
        guard groups.indices.contains(index) else { return nil }
        return groups[index][side] ?? groups[index][.both]
    }
}

public extension WorkoutEditor {
    // MARK: Sätze anlegen und ändern

    func addSet(to entry: WorkoutExercise) {
        perform {
            let created = try workouts.addSet(to: entry, type: .working, sides: sides(for: entry.exercise))
            carryTechnique(to: created, in: entry)
            try workouts.save()
        }
    }

    func delete(_ group: SetGroup) {
        guard let entry = group.sets.first?.workoutExercise else {
            perform { try workouts.delete(group.sets) }
            return
        }
        let snapshot = RemovedSetGroup(group)
        perform { try workouts.delete(group.sets) }
        offerUndo(String(localized: "Satz gelöscht")) { editor in
            editor.restore(snapshot, in: entry)
        }
    }

    func setType(_ type: SetType, for group: SetGroup) {
        perform {
            for set in group.sets {
                set.type = type
            }
            try workouts.save()
        }
    }

    /// Ändert die Werte eines Satzes und speichert sofort.
    func update(_ set: SetEntry, _ change: (inout SetValues) -> Void) {
        perform {
            var values = set.values
            change(&values)
            set.values = values
            try workouts.save()
        }
    }

    /// Übernimmt einen Vorschlag für alle Seiten einer Satzgruppe (WO-04). RIR bleibt erhalten.
    /// Partnersätze bleiben unberührt.
    func apply(_ values: SetValues, to group: SetGroup) {
        perform {
            for set in group.userSets {
                var newValues = values
                newValues.rir = set.rir
                set.values = newValues
            }
            try workouts.save()
        }
    }

    /// Hakt einen Satz ab bzw. öffnet ihn wieder. Leere Werte werden aus dem Platzhalter gefüllt
    /// („wie geplant erledigt“, WO-04), und das Körpergewicht wird gespeichert (WO-09).
    func toggleCompletion(of group: SetGroup, in entry: WorkoutExercise) {
        if group.isCompleted {
            perform {
                for set in group.sets {
                    set.completedAt = nil
                }
                try workouts.save()
            }
            return
        }

        let before = group.sets.map { ($0, $0.values, $0.bodyweightSnapshot) }
        let completionDate = mode == .live ? Date.now : workout.startedAt
        let usesBodyweight = entry.exercise?.kind.usesBodyweight == true
        let bodyweight = usesBodyweight ? currentBodyweight : nil
        perform {
            for set in group.sets {
                if let placeholder = placeholder(for: set, in: entry) {
                    set.values = set.values.filled(from: placeholder)
                }
                if set.participant == .user {
                    set.bodyweightSnapshot = set.bodyweightSnapshot ?? bodyweight
                }
                if let kind = entry.exercise?.kind {
                    normalizeHiddenLoad(of: set, kind: kind)
                }
                stampImplementCount(on: set, in: entry)
                set.completedAt = completionDate
            }
            try workouts.save()
        }
        markCompleted(group, in: entry)
        offerUndo(String(localized: "Satz abgehakt")) { editor in
            // Genau den Stand vor dem Haken zurück: leere Felder wieder leer, kein Zeitstempel, keine Pause.
            editor.perform {
                for (set, values, bodyweight) in before {
                    set.values = values
                    set.bodyweightSnapshot = bodyweight
                    set.completedAt = nil
                }
                try editor.workouts.save()
            }
            editor.onUndoCompletion?()
        }
    }

    // MARK: Werte vom letzten Mal und Vorschläge

    /// Letzte Ausführung auf demselben Gerät, ohne Partnersätze.
    func lastPerformance(for entry: WorkoutExercise) -> LastPerformance {
        cachedLastPerformance(for: entry) {
            guard let exercise = entry.exercise,
                  let previous = workouts.lastPerformance(of: exercise, variant: entry.variant, before: workout.startedAt)
            else { return .none }

            let groups = previous.setGroups.compactMap { group -> [SetSide: SetValues]? in
                let sets = group.sets.filter { $0.isCompleted && $0.participant == .user }
                guard !sets.isEmpty else { return nil }
                return Dictionary(sets.map { ($0.side, $0.values) }) { first, _ in first }
            }
            return LastPerformance(date: previous.workout?.startedAt, groups: groups)
        }
    }

    /// Grauer Platzhalter für leere Felder: vorheriger Satz in diesem Training, sonst das Tagesziel
    /// (Overload), sonst das letzte Mal, sonst die Zielwerte aus dem Plan-Tag.
    func placeholder(for set: SetEntry, in entry: WorkoutExercise) -> SetValues? {
        let groups = entry.setGroups
        guard let index = groups.firstIndex(where: { $0.order == set.order }) else { return nil }
        let kind = entry.exercise?.kind ?? .weightReps
        // Ein Aufwärmsatz taugt nicht als Vorlage für den ersten Arbeitssatz.
        let followsWarmup = index > 0 && groups[index - 1].type == .warmup && groups[index].type != .warmup
        if index > 0, !followsWarmup, let previous = groups[index - 1].set(for: set.side, participant: set.participant),
           !previous.values.isEmpty(for: kind) {
            return previous.values
        }
        // „Letztes Mal“ gibt es nur für Jonathan; der Partner übernimmt nur Werte aus diesem Training.
        guard set.participant == .user else { return nil }
        // Das Tagesziel (Overload) steht direkt im ersten offenen Arbeitssatz. Abhaken übernimmt es.
        if groups[index].type != .warmup, let target = targetValues(for: entry) {
            return target
        }
        return lastPerformance(for: entry).values(at: index, side: set.side)
            ?? plannedValues(at: index, in: entry)
            ?? lastPerformanceOnAnyDevice(for: entry).values(at: index, side: set.side)
            ?? repRangeValues(for: entry, kind: kind)
    }

    /// Letzte Ausführung der Übung auf irgendeinem Gerät. Fallback, wenn es auf dem gewählten Gerät noch
    /// keinen Verlauf gibt (z. B. neues Gerät angelegt): Das Gewicht ist dann wenigstens ein Anhaltspunkt.
    func lastPerformanceOnAnyDevice(for entry: WorkoutExercise) -> LastPerformance {
        cachedAnyDevicePerformance(for: entry) {
            guard let exercise = entry.exercise else { return .none }
            let previous = (exercise.workoutExercises ?? [])
                .filter { candidate in
                    guard let other = candidate.workout, other.id != workout.id, other.endedAt != nil,
                          other.startedAt < workout.startedAt else { return false }
                    return (candidate.sets ?? []).contains(where: \.isCompleted)
                }
                .max { ($0.workout?.startedAt ?? .distantPast) < ($1.workout?.startedAt ?? .distantPast) }
            guard let previous else { return .none }
            let groups = previous.setGroups.compactMap { group -> [SetSide: SetValues]? in
                let sets = group.sets.filter { $0.isCompleted && $0.participant == .user }
                guard !sets.isEmpty else { return nil }
                return Dictionary(sets.map { ($0.side, $0.values) }) { first, _ in first }
            }
            return LastPerformance(date: previous.workout?.startedAt, groups: groups)
        }
    }

    /// Ganz ohne Verlauf und Plan-Werte: wenigstens die untere Wdh.-Grenze aus Plan bzw. Übung,
    /// damit beim ersten Mal nicht nur Striche dastehen.
    private func repRangeValues(for entry: WorkoutExercise, kind: ExerciseKind) -> SetValues? {
        guard kind != .cardio, kind != .duration, let range = target(for: entry).repRange else { return nil }
        return SetValues(reps: range.lower)
    }

    /// Werte desselben Satzes beim letzten Mal (WO-31), z. B. für „Letztes Mal 80 kg × 8“. Nur Arbeitssätze von Jonathan.
    func lastValues(for group: SetGroup, in entry: WorkoutExercise) -> SetValues? {
        guard group.type != .warmup, let set = group.userSets.first, let kind = entry.exercise?.kind,
              let index = entry.setGroups.firstIndex(where: { $0.order == group.order }),
              let values = lastPerformance(for: entry).values(at: index, side: set.side),
              !values.isEmpty(for: kind) else { return nil }
        return values
    }

    /// Unterschied des Satzes zum selben Satz beim letzten Mal (WO-31), z. B. „+2,5 kg“.
    /// Vergleicht, was gerade im Satz steht: eingetragene Werte, sonst den Platzhalter. Nur Arbeitssätze von Jonathan.
    func comparison(for group: SetGroup, in entry: WorkoutExercise) -> SetComparison? {
        guard group.type != .warmup, let set = group.userSets.first, let kind = entry.exercise?.kind,
              let index = entry.setGroups.firstIndex(where: { $0.order == group.order }) else { return nil }
        let shown = set.values.isEmpty(for: kind) ? placeholder(for: set, in: entry) : set.values
        guard let shown else { return nil }
        return SetComparison.make(current: shown, last: lastPerformance(for: entry).values(at: index, side: set.side), kind: kind)
    }

    /// Tagesziel aus dem Overload-Vorschlag als Satzwerte, aber nur bei gleichem Gewicht (eine Wdh. mehr, halten).
    ///
    /// Ein anderes Gewicht trägt Gravity nicht selbst ein: Das bietet `progressionOffer(for:)` am Satz an,
    /// und Jonathan entscheidet, ob er es übernimmt.
    func targetValues(for entry: WorkoutExercise) -> SetValues? {
        guard mode == .live, let suggestion = overloadSuggestion(for: entry), !suggestion.changesWeight else { return nil }
        return SetValues(weight: suggestion.weight, reps: suggestion.reps)
    }

    /// Kurz- und Kettlebells gibt es nur in festen Stufen, dort bleibt der Gerätschritt.
    private func allowsFinerWeightSteps(_ entry: WorkoutExercise) -> Bool {
        let equipment = entry.variant?.equipment ?? entry.exercise?.equipment ?? .other
        return equipment != .dumbbell && equipment != .kettlebell
    }

    /// Zielwerte des passenden Satzes im Plan-Tag (Satz-Tabelle im Plan-Builder).
    private func plannedValues(at index: Int, in entry: WorkoutExercise) -> SetValues? {
        guard let planned = plannedEntry(for: entry)?.orderedSets, planned.indices.contains(index) else { return nil }
        return planned[index].targetValues(for: entry.exercise?.kind ?? .weightReps)
    }

    /// Vorschlags-Chips für eine offene Satzgruppe (WO-04).
    func suggestions(for group: SetGroup, in entry: WorkoutExercise) -> [SetSuggestion] {
        guard let exercise = entry.exercise, let set = group.sets.first else { return [] }
        let groups = entry.setGroups
        let index = groups.firstIndex { $0.order == group.order } ?? 0
        let previous = index > 0 ? groups[index - 1].set(for: set.side)?.values : nil
        return QuickInputSuggestions.make(
            kind: exercise.kind,
            current: set.values,
            previousSet: previous,
            lastTime: lastPerformance(for: entry).values(at: index, side: set.side),
            weightStep: exercise.weightStep(for: entry.variant),
            allowsFinerSteps: allowsFinerWeightSteps(entry),
            placeholder: placeholder(for: set, in: entry),
            availableWeights: availableWeights(for: entry)
        )
    }

    // MARK: Körpergewicht (WO-09)

    /// Letztes eingetragenes Körpergewicht in kg.
    var currentBodyweight: Double? {
        _ = revision
        return (try? bodyweightRepository.latest(.bodyWeight))?.value
    }

    /// Trägt das Körpergewicht ein und ergänzt es bei bereits abgehakten Bodyweight-Sätzen.
    func logBodyweight(_ kilograms: Double) {
        perform {
            let date = mode == .live ? Date.now : workout.startedAt
            try bodyweightRepository.add(.bodyWeight, value: kilograms, at: date)
            for entry in exercises where entry.exercise?.kind.usesBodyweight == true {
                for set in entry.sets ?? [] where set.isCompleted && set.bodyweightSnapshot == nil {
                    set.bodyweightSnapshot = kilograms
                }
            }
            try workouts.save()
        }
    }

    // MARK: Training

    func updateLockerNumber(_ number: String) {
        perform {
            let trimmed = number.trimmingCharacters(in: .whitespacesAndNewlines)
            workout.lockerNumber = trimmed.isEmpty ? nil : trimmed
            try workouts.save()
        }
    }

    /// Ändert Datum und Uhrzeit eines nachgetragenen Trainings (WO-21).
    func reschedule(start: Date, end: Date) {
        perform { try workouts.reschedule(workout, start: start, end: end) }
    }
}

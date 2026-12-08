import Domain
import Foundation
import Persistence

/// Calisthenics im Training: Griff, Band, Kipping, angelegte Weste/Gürtel und Halte-Timer
/// (CA-02, CA-04, CA-06 bis CA-08).
///
/// Griff und Band gelten für die ganze Übung (alle offenen Sätze), einzelne Sätze lassen sich
/// abweichend markieren. Neue Sätze übernehmen beides vom Satz davor bzw. vom letzten Mal.
public extension WorkoutEditor {
    // MARK: Griff (CA-07)

    /// Griff der Übung: der des nächsten offenen Satzes, sonst des letzten.
    func grip(for entry: WorkoutExercise) -> Grip? {
        representativeSet(of: entry)?.technique.grip
    }

    /// Setzt den Griff für alle offenen Sätze der Übung.
    func setGrip(_ grip: Grip?, for entry: WorkoutExercise) {
        perform {
            for set in openUserSets(of: entry) {
                set.technique.grip = grip
            }
            try workouts.save()
        }
    }

    /// Setzt den Griff nur für diesen Satz.
    func setGrip(_ grip: Grip?, for group: SetGroup) {
        perform {
            for set in group.userSets {
                set.technique.grip = grip
            }
            try workouts.save()
        }
    }

    // MARK: Sauberkeit (CA-08)

    func quality(of group: SetGroup) -> RepQuality {
        group.userSets.first?.technique.quality ?? .clean
    }

    func setQuality(_ quality: RepQuality, for group: SetGroup) {
        perform {
            for set in group.userSets {
                set.technique.quality = quality
            }
            try workouts.save()
        }
    }

    // MARK: Band (CA-04)

    func band(for entry: WorkoutExercise) -> ResistanceBand? {
        representativeSet(of: entry)?.technique.band
    }

    /// Legt ein Band für alle offenen Sätze an bzw. nimmt es ab. Die Hilfe in kg zählt als Unterstützung.
    func setBand(_ band: ResistanceBand?, for entry: WorkoutExercise) {
        perform {
            for set in openUserSets(of: entry) {
                Self.apply(band: band, to: set)
            }
            try workouts.save()
        }
    }

    // MARK: Weste und Gürtel (CA-06)

    var wornLoad: WornLoad? {
        _ = revision
        return workout.wornLoad
    }

    /// Legt Weste oder Gürtel an (bzw. ab mit `nil`). Gilt ab sofort für alle offenen Sätze von
    /// Körpergewichtsübungen und für jeden später hinzugefügten.
    func putOn(_ load: WornLoad?) {
        perform {
            workout.wornLoad = load
            for entry in exercises where entry.exercise?.kind.supportsWornLoad == true {
                for set in openUserSets(of: entry) {
                    Self.apply(wornLoad: load, to: set)
                }
            }
            try workouts.save()
        }
    }

    // MARK: Halte-Timer (CA-02)

    /// Übernimmt die gestoppte Haltezeit und hakt den Satz ab (startet damit auch die Pause).
    func completeHold(_ group: SetGroup, seconds: Double, in entry: WorkoutExercise) {
        perform {
            for set in group.userSets {
                set.durationSeconds = seconds.rounded()
            }
            try workouts.save()
        }
        if !group.isCompleted {
            toggleCompletion(of: group, in: entry)
        }
    }

    /// Zielzeit für den Halte-Timer: Platzhalter des Satzes (vorheriger Satz, letztes Mal, Plan).
    func holdTarget(for group: SetGroup, in entry: WorkoutExercise) -> Double? {
        guard let set = group.userSets.first else { return nil }
        return set.durationSeconds ?? placeholder(for: set, in: entry)?.durationSeconds
    }

    // MARK: EMOM/AMRAP (CA-10)

    /// Hängt das Ergebnis eines Intervall-Timers als Zeile an die Trainingsnotiz, z. B. „AMRAP 10 min: 7 Runden“.
    func logInterval(_ summary: String) {
        perform {
            let existing = workout.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            workout.notes = existing.isEmpty ? summary : "\(existing)\n\(summary)"
            try workouts.save()
        }
    }

    // MARK: Übernahme auf neue Sätze

    /// Gibt neuen Sätzen Griff und Band des Satzes davor (bzw. vom letzten Mal) und die angelegte Weste.
    internal func carryTechnique(to sets: [SetEntry], in entry: WorkoutExercise) {
        guard let kind = entry.exercise?.kind, kind.isCalisthenics else { return }
        let source = previousTechnique(before: sets, in: entry)
        for set in sets where set.participant == .user {
            set.technique.grip = source?.grip
            if kind.supportsBand {
                Self.apply(band: source?.band, to: set)
            }
            if kind.supportsWornLoad {
                Self.apply(wornLoad: workout.wornLoad, to: set)
            }
        }
    }

    /// Beim Abhaken: Bei reinen Körpergewichtsübungen sind Zusatz und Hilfe nicht sichtbar. Sie kommen deshalb
    /// nur aus Weste und Band dieses Satzes, nie aus dem Platzhalter (sonst erbte man die Weste vom letzten Mal).
    internal func normalizeHiddenLoad(of set: SetEntry, kind: ExerciseKind) {
        guard kind == .bodyweight, set.participant == .user else { return }
        let technique = set.technique
        set.addedWeight = technique.wornLoad == nil ? nil : (workout.wornLoad?.kilograms ?? set.addedWeight)
        set.assistWeight = technique.band?.assistKilograms
    }

    // MARK: Helfer

    private func representativeSet(of entry: WorkoutExercise) -> SetEntry? {
        let groups = entry.setGroups
        let group = groups.first { !$0.isCompleted } ?? groups.last
        return group?.userSets.first
    }

    private func openUserSets(of entry: WorkoutExercise) -> [SetEntry] {
        (entry.sets ?? []).filter { !$0.isCompleted && $0.participant == .user }
    }

    /// Technik des Satzes vor den neuen Sätzen in diesem Training, sonst vom letzten Mal.
    private func previousTechnique(before sets: [SetEntry], in entry: WorkoutExercise) -> SetTechnique? {
        let newIDs = Set(sets.map(\.id))
        let previous = (entry.sets ?? [])
            .filter { !newIDs.contains($0.id) && $0.participant == .user }
            .max { $0.order < $1.order }
        if let previous { return previous.technique }
        guard let exercise = entry.exercise,
              let last = workouts.lastPerformance(of: exercise, variant: entry.variant, before: workout.startedAt)
        else { return nil }
        return (last.sets ?? []).first { $0.isCompleted && $0.participant == .user }?.technique
    }

    private static func apply(band: ResistanceBand?, to set: SetEntry) {
        let hadBand = set.technique.band != nil
        set.technique.band = band
        if let band {
            set.assistWeight = band.assistKilograms
        } else if hadBand {
            set.assistWeight = nil
        }
    }

    private static func apply(wornLoad: WornLoad?, to set: SetEntry) {
        if let wornLoad {
            // Ein selbst eingetragenes Zusatzgewicht (z. B. Scheibe am Gürtel) bleibt stehen.
            guard set.addedWeight == nil || set.technique.wornLoad != nil else { return }
            set.technique.wornLoad = wornLoad.kind
            set.addedWeight = wornLoad.kilograms
        } else if set.technique.wornLoad != nil {
            set.technique.wornLoad = nil
            set.addedWeight = nil
        }
    }
}

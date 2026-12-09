import Domain
import Foundation
import Persistence

// Schnelles und genaues Eintragen im Training: Gerätegewichte, Hinweis auf unpassende Gewichte,
// Dropsets und Teilwiederholungen, Wdh. aus der Live Activity und „Rückgängig“.

/// Aktion, die sich kurz nach dem Ausführen zurücknehmen lässt (Abhaken, Satz löschen, Übung entfernen).
public struct PendingUndo: Identifiable {
    public let id = UUID()
    /// Kurzer Text für die Leiste, z. B. „Satz gelöscht“.
    public let message: String
    let action: @MainActor (WorkoutEditor) -> Void
}

/// Gewicht, das es am gewählten Gerät nicht gibt, mit den nächsten passenden Stufen.
public struct UnavailableWeight: Hashable, Sendable {
    public let entered: Double
    public let below: Double?
    public let above: Double?
}

public extension WorkoutEditor {
    // MARK: Gewichte des Geräts (EX-07)

    /// Gewichte, die es für die Übung auf dem gewählten Gerät gibt.
    func availableWeights(for entry: WorkoutExercise) -> AvailableWeights {
        let key = "\(entry.exercise?.id.uuidString ?? "-")|\(entry.variant?.id.uuidString ?? "-")"
        if let cached = availableWeightsCache[key] { return cached }
        let plates = trainingSettings.plates.filter { $0.pairs > 0 }.map { (weight: $0.weight, pairs: $0.pairs) }
        let weights = entry.exercise?.availableWeights(for: entry.variant, plates: plates, barWeight: trainingSettings.barWeight)
            ?? .continuous(step: 2.5)
        availableWeightsCache[key] = weights
        return weights
    }

    /// Eingetragenes Gewicht, das es am Gerät nicht gibt, oder `nil`.
    ///
    /// Geprüft wird nur, was Jonathan selbst eingetragen hat (keine Platzhalter), und nur bei Geräten mit
    /// fester Gewichtsliste: Bei einem bloßen Schritt wäre jeder Hinweis geraten.
    func unavailableWeight(in group: SetGroup, of entry: WorkoutExercise) -> UnavailableWeight? {
        let weights = availableWeights(for: entry)
        guard weights.isFixed, let kind = entry.exercise?.kind else { return nil }
        for set in group.userSets {
            guard let entered = set.values.load(for: kind), !weights.contains(entered) else { continue }
            let (below, above) = weights.neighbors(of: entered)
            return UnavailableWeight(entered: entered, below: below, above: above)
        }
        return nil
    }

    /// Ersetzt das unpassende Gewicht in allen Sätzen der Gruppe durch `weight`.
    func replaceWeight(in group: SetGroup, of entry: WorkoutExercise, with weight: Double) {
        guard let kind = entry.exercise?.kind else { return }
        perform {
            for set in group.userSets {
                var values = set.values
                values.setLoad(weight, for: kind)
                set.values = values
            }
            try workouts.save()
        }
    }

    // MARK: Dropsets und Teilwiederholungen

    /// Hängt direkt hinter `group` einen Dropset an: rund 20 % leichter, auf eine echte Stufe des Geräts gerundet.
    func addDropSet(after group: SetGroup, in entry: WorkoutExercise, share: Double = 0.2) {
        let kind = entry.exercise?.kind ?? .weightReps
        let weights = availableWeights(for: entry)
        var source: Double?
        if let set = group.userSets.first {
            source = set.values.load(for: kind) ?? placeholder(for: set, in: entry)?.load(for: kind)
        }
        perform {
            let sets = try workouts.insertSet(to: entry, type: .drop, sides: sides(for: entry.exercise), at: group.order + 1)
            if let source {
                let dropped = weights.dropped(from: source, by: share)
                for set in sets {
                    var values = set.values
                    values.setLoad(dropped, for: kind)
                    set.values = values
                }
            }
            try workouts.save()
        }
    }

    /// Teilwiederholungen nach den vollen Wdh. (z. B. „8 + 2“); `nil` entfernt sie.
    func setPartialReps(_ partialReps: Int?, for group: SetGroup) {
        perform {
            for set in group.userSets {
                set.partialReps = partialReps.flatMap { $0 > 0 ? $0 : nil }
            }
            try workouts.save()
        }
    }

    // MARK: Live Activity (SY-02)

    /// Ändert die Wdh. des nächsten offenen Satzes, ausgehend vom eingetragenen Wert oder vom Platzhalter.
    ///
    /// Der Platzhalter wird dabei komplett übernommen (Gewicht, Zusatz usw.). Sonst wäre der Satz nach dem
    /// Eintragen der Wdh. nicht mehr leer, der Platzhalter fiele weg und das Gewicht verschwände („– × 5“).
    func adjustRepsOfNextSet(by delta: Int) {
        guard let entry = currentExercise,
              let group = entry.setGroups.first(where: { !$0.isCompleted })
        else { return }
        perform {
            for set in group.userSets {
                var values = set.values
                if let shown = placeholder(for: set, in: entry) {
                    values = values.filled(from: shown)
                }
                values.reps = max((values.reps ?? 0) + delta, 0)
                set.values = values
            }
            try workouts.save()
        }
    }

    // MARK: Schnellknöpfe (WO-30)

    /// Trägt `values` in den Satz ein und hakt ihn in einem Schritt ab. Ohne Werte gilt, was grau angezeigt wird.
    func complete(_ group: SetGroup, in entry: WorkoutExercise, with values: SetValues?) {
        guard !group.isCompleted else { return }
        if let values {
            apply(values, to: group)
        }
        guard let refreshed = entry.setGroups.first(where: { $0.order == group.order }) else { return }
        toggleCompletion(of: refreshed, in: entry)
    }

    // MARK: Apple Watch

    /// Hakt den Satz mit `setID` mit den Werten von der Watch ab. Ein schon erledigter oder gelöschter Satz
    /// wird ignoriert, damit ein verspätet zugestellter Haken nie einen anderen Satz trifft.
    func completeSet(id setID: UUID, load: Double?, reps: Int?) {
        for entry in exercises {
            guard let group = entry.setGroups.first(where: { $0.sets.contains { $0.id == setID } }) else { continue }
            guard !group.isCompleted else { return }
            let kind = entry.exercise?.kind ?? .weightReps
            perform {
                for set in group.userSets {
                    var values = set.values
                    if let load { values.setLoad(load, for: kind) }
                    if let reps { values.reps = reps }
                    set.values = values
                }
                try workouts.save()
            }
            if let refreshed = entry.setGroups.first(where: { $0.order == group.order }) {
                toggleCompletion(of: refreshed, in: entry)
            }
            return
        }
    }

    // MARK: Rückgängig

    /// Nimmt die letzte Aktion zurück.
    func undo() {
        guard let pendingUndo else { return }
        self.pendingUndo = nil
        pendingUndo.action(self)
    }

    /// Blendet „Rückgängig“ aus, ohne etwas zu ändern.
    func dismissUndo(_ id: PendingUndo.ID) {
        if pendingUndo?.id == id {
            pendingUndo = nil
        }
    }

    internal func offerUndo(_ message: String, action: @escaping @MainActor (WorkoutEditor) -> Void) {
        pendingUndo = PendingUndo(message: message, action: action)
    }

    internal func restore(_ snapshot: RemovedSetGroup, in entry: WorkoutExercise) {
        perform {
            let userSides = snapshot.sets.filter { $0.participant == .user }.map(\.side)
            var restored = try workouts.insertSet(to: entry, type: snapshot.type, sides: userSides, at: snapshot.order)
            if snapshot.sets.contains(where: { $0.participant == .partner }) {
                restored.append(try workouts.addPartnerSet(to: entry, order: snapshot.order, type: snapshot.type))
            }
            for set in restored {
                snapshot.sets.first { $0.side == set.side && $0.participant == set.participant }?.apply(to: set)
            }
            try workouts.save()
        }
    }

    internal func restore(_ snapshot: RemovedExercise) {
        guard let exercise = snapshot.exercise else { return }
        perform {
            let entry = try workouts.addExercise(exercise, variant: snapshot.variant, to: workout)
            try workouts.move(entry, to: snapshot.index)
            entry.supersetGroup = snapshot.supersetGroup
            entry.skippedBecauseBusy = snapshot.skippedBecauseBusy
            for group in snapshot.groups {
                let userSides = group.sets.filter { $0.participant == .user }.map(\.side)
                var restored = try workouts.addSet(to: entry, type: group.type, sides: userSides.isEmpty ? [.both] : userSides)
                if group.sets.contains(where: { $0.participant == .partner }), let order = restored.first?.order {
                    restored.append(try workouts.addPartnerSet(to: entry, order: order, type: group.type))
                }
                for set in restored {
                    group.sets.first { $0.side == set.side && $0.participant == set.participant }?.apply(to: set)
                }
            }
            try workouts.save()
        }
    }
}

// MARK: - Schnappschüsse für „Rückgängig“

/// Werte eines gelöschten Satzes.
struct RemovedSet {
    let side: SetSide
    let participant: SetParticipant
    let values: SetValues
    let bodyweightSnapshot: Double?
    let completedAt: Date?

    init(_ set: SetEntry) {
        side = set.side
        participant = set.participant
        values = set.values
        bodyweightSnapshot = set.bodyweightSnapshot
        completedAt = set.completedAt
    }

    @MainActor
    func apply(to set: SetEntry) {
        set.values = values
        set.bodyweightSnapshot = bodyweightSnapshot
        set.completedAt = completedAt
    }
}

/// Eine gelöschte Satzgruppe (bei Unilateral links und rechts, ggf. mit Partnersatz).
struct RemovedSetGroup {
    let order: Int
    let type: SetType
    let sets: [RemovedSet]

    init(_ group: SetGroup) {
        order = group.order
        type = group.type
        sets = group.sets.map(RemovedSet.init)
    }
}

/// Eine entfernte Übung mit Position, Gerät und allen Sätzen.
struct RemovedExercise {
    let exercise: Exercise?
    let variant: ExerciseVariant?
    let name: String
    let index: Int
    let supersetGroup: Int?
    let skippedBecauseBusy: Bool
    let groups: [RemovedSetGroup]

    @MainActor
    init(_ entry: WorkoutExercise) {
        exercise = entry.exercise
        variant = entry.variant
        name = entry.exercise?.name ?? String(localized: "Übung")
        index = entry.workout?.orderedExercises.firstIndex { $0.id == entry.id } ?? entry.order
        supersetGroup = entry.supersetGroup
        skippedBecauseBusy = entry.skippedBecauseBusy
        groups = entry.setGroups.map(RemovedSetGroup.init)
    }
}

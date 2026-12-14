import Domain
import Foundation
import Persistence

/// Wo das Training gerade steht: welcher Satz als Nächstes dran ist.
/// Grundlage für die schwebende Satzleiste, die Live Activity und die Dynamic Island.
public enum SetPosition: Equatable, Sendable {
    /// Arbeitssatz `number` von `total` (1-basiert, ohne Aufwärmsätze).
    case working(number: Int, total: Int)
    case warmup
    case allDone
    case noExercise

    /// „Satz 2 von 4“, „Aufwärmen“ usw.
    public var label: String {
        switch self {
        case .working(let number, let total): String(localized: "Satz \(number) von \(total)")
        case .warmup: String(localized: "Aufwärmen")
        case .allDone: String(localized: "Alle Sätze erledigt")
        case .noExercise: String(localized: "Übung hinzufügen")
        }
    }
}

public extension WorkoutEditor {
    /// Öffnet die Eingabe für den Satz, der als Nächstes dran ist (Variante 3A).
    func requestInputForNextSet() {
        guard mode == .live, !isEverythingDone, let target = nextSetAfterCompletion() else { return }
        inputRequest = SetInputRequest(entryID: target.entryID, order: target.order)
    }

    /// Ob alle Arbeitssätze aller Übungen abgehakt sind. Offene Aufwärmsätze zählen nicht:
    /// Sie fallen beim Beenden ohnehin weg.
    var isEverythingDone: Bool {
        let all = exercises
        return !all.isEmpty && all.allSatisfy { entry in
            entry.setGroups.allSatisfy { $0.isCompleted || $0.type == .warmup }
        }
    }

    /// Nächste offene Satzgruppe einer Übung.
    func nextOpenGroup(in entry: WorkoutExercise) -> SetGroup? {
        entry.setGroups.first { !$0.isCompleted }
    }

    /// Position des nächsten offenen Satzes in einer Übung.
    func setPosition(in entry: WorkoutExercise?) -> SetPosition {
        guard let entry else { return .noExercise }
        guard let next = nextOpenGroup(in: entry) else { return .allDone }
        let working = entry.setGroups.filter { $0.type != .warmup }
        if let index = working.firstIndex(where: { $0.order == next.order }) {
            return .working(number: index + 1, total: working.count)
        }
        return .warmup
    }

    /// Die nächste Übung nach `entry`, die noch offene Sätze hat.
    func upcomingExercise(after entry: WorkoutExercise?) -> WorkoutExercise? {
        guard let entry else { return nil }
        return exercises
            .drop { $0.id != entry.id }
            .dropFirst()
            .first { $0.setGroups.contains { !$0.isCompleted } }
    }

    /// Werte des nächsten offenen Satzes; leere Felder kommen aus dem Platzhalter (vorheriger Satz oder letztes Mal).
    func nextValues(in entry: WorkoutExercise) -> SetValues? {
        guard let set = nextOpenGroup(in: entry)?.sets.first else { return nil }
        let kind = entry.exercise?.kind ?? .weightReps
        return set.values.isEmpty(for: kind) ? placeholder(for: set, in: entry) : set.values
    }

    /// Wohin die Liste nach einem Haken scrollt: Übung und Satz, die als Nächstes dran sind.
    ///
    /// Im Supersatz ist das die nächste Übung der Gruppe mit offenem Satz (A, B, A, B …),
    /// sonst der nächste offene Satz der aktuellen Übung.
    func nextSetAfterCompletion() -> (entryID: UUID, order: Int)? {
        let ordered = exercises
        if let completedID = lastCompletedEntryID,
           let index = ordered.firstIndex(where: { $0.id == completedID }),
           let group = ordered[index].supersetGroup {
            let members = supersetMembers(around: index, group: group, in: ordered)
            if let position = members.firstIndex(where: { $0.id == completedID }) {
                let rotated = Array(members[(position + 1)...]) + Array(members[...position])
                if let entry = rotated.first(where: { nextOpenGroup(in: $0) != nil }), let next = nextOpenGroup(in: entry) {
                    return (entry.id, next.order)
                }
            }
        }
        guard let entry = currentExercise, let next = nextOpenGroup(in: entry) else { return nil }
        return (entry.id, next.order)
    }

    /// Zusammenhängende Übungen mit derselben Supersatz-Nummer um `index`.
    private func supersetMembers(around index: Int, group: Int, in ordered: [WorkoutExercise]) -> [WorkoutExercise] {
        var start = index
        while start > 0, ordered[start - 1].supersetGroup == group {
            start -= 1
        }
        var end = index
        while end + 1 < ordered.count, ordered[end + 1].supersetGroup == group {
            end += 1
        }
        return Array(ordered[start...end])
    }
}

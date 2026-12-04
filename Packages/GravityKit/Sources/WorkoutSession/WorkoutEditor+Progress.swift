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
}

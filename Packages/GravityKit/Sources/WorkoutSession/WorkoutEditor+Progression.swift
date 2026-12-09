import Domain
import Foundation
import Persistence
import ProgressionEngine

/// Vorschlag am aktuellen Satz, heute ein anderes Gewicht zu nehmen (WO-18, doppelte Progression).
///
/// Gravity trägt das neue Gewicht nicht selbst ein: Der Satz zeigt weiter das letzte Mal, und der Vorschlag
/// steht als Angebot darunter („Heute 82,5 kg probieren“). Übernehmen oder Wegtippen entscheidet Jonathan.
public struct ProgressionOffer: Equatable, Sendable {
    public enum Direction: Sendable {
        /// Letztes Mal alle Ziel-Wdh. geschafft: einen Gewichtsschritt rauf.
        case heavier
        /// Mehrmals verfehlt: einen Schritt leichter.
        case lighter
    }

    public let direction: Direction
    /// Vorgeschlagenes Gewicht und die Wdh., mit denen man dort startet (unteres Ende des Bereichs).
    public let weight: Double
    public let reps: Int
    /// Höchstes Arbeitsgewicht beim letzten Mal.
    public let previousWeight: Double
    /// Obere Ziel-Wdh. des Bereichs, z. B. 12 bei „8–12“.
    public let targetReps: Int

    public var values: SetValues {
        SetValues(weight: weight, reps: reps)
    }
}

public extension WorkoutEditor {
    /// Angebot für eine Übung, solange ihr erster Arbeitssatz offen ist und es weder übernommen noch weggetippt wurde.
    func progressionOffer(for entry: WorkoutExercise) -> ProgressionOffer? {
        guard mode == .live, !declinedProgressionOffers.contains(entry.id),
              let suggestion = overloadSuggestion(for: entry), suggestion.changesWeight,
              let range = target(for: entry).repRange,
              let previous = recentResults(for: entry, limit: 1).first?.map(\.weight).max()
        else { return nil }
        let working = entry.setGroups.filter { $0.type != .warmup }
        // Nach dem ersten Arbeitssatz ist die Entscheidung gefallen; ein eingetragenes Gewicht ebenso.
        guard let first = working.first, !first.isCompleted, first.userSets.allSatisfy({ $0.weight == nil }) else { return nil }
        return ProgressionOffer(
            direction: suggestion.weight > previous ? .heavier : .lighter,
            weight: suggestion.weight,
            reps: suggestion.reps,
            previousWeight: previous,
            targetReps: range.upper
        )
    }

    /// Trägt das vorgeschlagene Gewicht in alle offenen Arbeitssätze ein. Rückgängig über die Rückgängig-Leiste.
    func acceptProgressionOffer(_ offer: ProgressionOffer, for entry: WorkoutExercise) {
        let open = entry.setGroups.filter { !$0.isCompleted && $0.type != .warmup }
        let before = open.flatMap(\.userSets).map { ($0, $0.values) }
        for group in open {
            apply(offer.values, to: group)
        }
        offerUndo(String(localized: "Neues Gewicht übernommen")) { editor in
            editor.perform {
                for (set, values) in before {
                    set.values = values
                }
                try editor.workouts.save()
            }
        }
    }

    /// Blendet das Angebot für diese Übung im laufenden Training aus.
    func declineProgressionOffer(for entry: WorkoutExercise) {
        declinedProgressionOffers.insert(entry.id)
    }
}

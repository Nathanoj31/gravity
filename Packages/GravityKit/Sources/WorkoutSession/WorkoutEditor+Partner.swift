import Domain
import Foundation
import Persistence

/// Trainingspartner-Modus (WO-17): Jede Satzgruppe bekommt eine zweite Wertereihe für den Partner.
/// Partnersätze werden gespeichert, zählen aber nicht in Jonathans Statistik.
public extension WorkoutEditor {
    var partnerName: String? {
        _ = revision
        return workout.partnerName
    }

    /// Schaltet den Modus ein (`name`) oder aus (`nil`). Beim Ausschalten verschwinden nur offene, leere Partnersätze.
    func setPartner(_ name: String?) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        perform {
            if trimmed.isEmpty {
                workout.partnerName = nil
                let kind = { (set: SetEntry) in set.workoutExercise?.exercise?.kind ?? .weightReps }
                let unused = workout.orderedExercises
                    .flatMap { $0.sets ?? [] }
                    .filter { $0.participant == .partner && !$0.isCompleted && $0.values.isEmpty(for: kind($0)) }
                try workouts.delete(unused)
            } else {
                workout.partnerName = trimmed
            }
            try workouts.save()
        }
    }

    internal func addMissingPartnerSets() throws {
        guard workout.partnerName != nil else { return }
        for entry in workout.orderedExercises {
            for group in entry.setGroups where !group.isCompleted && !group.sets.contains(where: { $0.participant == .partner }) {
                try workouts.addPartnerSet(to: entry, order: group.order, type: group.type)
            }
        }
    }
}

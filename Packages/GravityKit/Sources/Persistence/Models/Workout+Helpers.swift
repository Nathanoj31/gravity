import Domain
import Foundation

public extension Workout {
    /// Übungen in Trainingsreihenfolge.
    var orderedExercises: [WorkoutExercise] {
        (exercises ?? []).sorted { $0.order < $1.order }
    }

    /// Dauer bis zum Ende bzw. bis `now`, solange das Training läuft.
    func duration(now: Date = .now) -> TimeInterval {
        max((endedAt ?? now).timeIntervalSince(startedAt), 0)
    }

    /// Alle abgehakten Sätze als Werte-Typen.
    var loggedSets: [LoggedSet] {
        orderedExercises.flatMap(\.loggedSets)
    }

    var totals: WorkoutTotals {
        WorkoutTotals(sets: loggedSets)
    }

    /// Anzeigename: eigener Titel oder die ersten Übungen.
    var displayTitle: String {
        if let title, !title.isEmpty { return title }
        let names = orderedExercises.compactMap { $0.exercise?.name }
        guard !names.isEmpty else { return "Training" }
        let shown = names.prefix(3).joined(separator: ", ")
        return names.count > 3 ? "\(shown) …" : shown
    }
}

public extension WorkoutExercise {
    /// Satzgruppen in Reihenfolge. Bei Unilateral-Übungen bilden links und rechts eine Gruppe (WO-08).
    var setGroups: [SetGroup] {
        let sorted = (sets ?? []).sorted { lhs, rhs in
            lhs.order == rhs.order ? lhs.side.sortIndex < rhs.side.sortIndex : lhs.order < rhs.order
        }
        var groups: [SetGroup] = []
        for set in sorted {
            if let last = groups.last, last.order == set.order {
                groups[groups.count - 1].sets.append(set)
            } else {
                groups.append(SetGroup(order: set.order, sets: [set]))
            }
        }
        return groups
    }

    var nextSetOrder: Int {
        ((sets ?? []).map(\.order).max() ?? -1) + 1
    }

    var loggedSets: [LoggedSet] {
        guard let kind = exercise?.kind else { return [] }
        return setGroups.flatMap(\.sets).filter(\.isCompleted).map { $0.logged(kind: kind) }
    }
}

/// Ein Satz in der Anzeige: ein Eintrag, bei Unilateral-Übungen links und rechts.
public struct SetGroup: Identifiable {
    public let order: Int
    public var sets: [SetEntry]

    public var id: Int { order }

    public var isCompleted: Bool {
        !sets.isEmpty && sets.allSatisfy(\.isCompleted)
    }

    public var type: SetType {
        sets.first?.type ?? .working
    }

    public func set(for side: SetSide) -> SetEntry? {
        sets.first { $0.side == side }
    }
}

public extension SetEntry {
    /// Messwerte als Werte-Typ. Setzen schreibt alle Felder zurück.
    var values: SetValues {
        get {
            var values = SetValues(
                weight: weight,
                reps: reps,
                rir: rir,
                addedWeight: addedWeight,
                assistWeight: assistWeight,
                durationSeconds: durationSeconds,
                distanceMeters: distanceMeters
            )
            values.incline = incline
            values.speedMetersPerSecond = speedMetersPerSecond
            values.watts = watts
            values.level = level
            return values
        }
        set {
            weight = newValue.weight
            reps = newValue.reps
            rir = newValue.rir
            addedWeight = newValue.addedWeight
            assistWeight = newValue.assistWeight
            durationSeconds = newValue.durationSeconds
            distanceMeters = newValue.distanceMeters
            incline = newValue.incline
            speedMetersPerSecond = newValue.speedMetersPerSecond
            watts = newValue.watts
            level = newValue.level
        }
    }

    func logged(kind: ExerciseKind) -> LoggedSet {
        LoggedSet(kind: kind, type: type, side: side, participant: participant, values: values, bodyweight: bodyweightSnapshot)
    }
}

extension SetSide {
    var sortIndex: Int {
        switch self {
        case .both: 0
        case .left: 1
        case .right: 2
        }
    }
}

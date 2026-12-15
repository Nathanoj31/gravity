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

    /// Trainingsart (Gym, Zuhause, GtG); Trainings vor Schema V5 gelten als Gym.
    var trainingKind: TrainingKind {
        get { TrainingKind(storedValue: trainingKindRaw) }
        set { trainingKindRaw = newValue.rawValue }
    }

    /// Fand im Gym statt; Zuhause-Einheiten, GtG, Spaziergänge und andere Health-Trainings zählen nicht (AN-05).
    var isGymSession: Bool {
        trainingKind == .gym && GymActivity.isGymSession(source: source, title: title)
    }

    /// Live geloggt oder nachgetragen, aber kein einziger Satz abgehakt: abgebrochen und ohne Inhalt.
    /// Aus Health übernommene Trainings haben nie Sätze und gelten deshalb nicht als leer.
    var isEmptySession: Bool {
        source != .imported && loggedSets.isEmpty
    }

    /// Zählt in allen Kennzahlen (Wochenziel, Serie, Kalender, Verlauf, Auswertungen):
    /// ein Gym-Training mit Inhalt. Die eine Regel, auf die sich alle Screens stützen.
    var countsAsTraining: Bool {
        isGymSession && !isEmptySession
    }

    /// Unter dieser Dauer gilt ein live geloggtes Training als Kurz- oder Testeinheit.
    static let shortSessionThreshold: TimeInterval = 5 * 60

    /// Live geloggt, mit Inhalt, aber kürzer als `shortSessionThreshold` – meist ein Test oder versehentlich gestartet.
    /// Zählt weiter in den Kennzahlen; Verlauf und Detailansicht kennzeichnen es nur.
    /// Zuhause- und GtG-Einheiten sind absichtlich kurz und gelten nie als Kurzeinheit.
    var isShortSession: Bool {
        trainingKind == .gym && source == .live && !isEmptySession && endedAt != nil && duration() < Self.shortSessionThreshold
    }

    /// Reine Cardio-Einheit (z. B. Gehen, Laufband): alle abgehakten Sätze sind Cardio,
    /// oder ein aus Health übernommenes Nicht-Gym-Training. Zeigt Dauer, Distanz und Tempo statt Sätzen und Volumen.
    var isCardioSession: Bool {
        let sets = loggedSets
        if sets.isEmpty { return source == .imported && !isGymSession }
        return sets.allSatisfy { $0.kind == .cardio }
    }

    /// Angelegte Weste oder Gürtel (CA-06); gilt für alle folgenden Bodyweight-Sätze.
    var wornLoad: WornLoad? {
        get { WornLoad(rawValue: wornLoadRaw) }
        set { wornLoadRaw = newValue?.rawValue }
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
        // Innerhalb einer Gruppe: erst Jonathans Sätze (links, rechts), dann die des Partners (WO-17).
        let sorted = (sets ?? []).sorted { lhs, rhs in
            if lhs.order != rhs.order { return lhs.order < rhs.order }
            if lhs.participant != rhs.participant { return lhs.participant == .user }
            return lhs.side.sortIndex < rhs.side.sortIndex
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

    /// Jonathans Satz für eine Seite.
    public func set(for side: SetSide) -> SetEntry? {
        set(for: side, participant: .user)
    }

    public func set(for side: SetSide, participant: SetParticipant) -> SetEntry? {
        sets.first { $0.side == side && $0.participant == participant }
    }

    /// Sätze, die Jonathan gehören (ohne Partner).
    public var userSets: [SetEntry] {
        sets.filter { $0.participant == .user }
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
            values.partialReps = partialReps
            values.implementCount = implementCount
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
            partialReps = newValue.partialReps
            implementCount = newValue.implementCount
        }
    }

    func logged(kind: ExerciseKind) -> LoggedSet {
        LoggedSet(
            kind: kind,
            type: type,
            side: side,
            participant: participant,
            values: values,
            bodyweight: bodyweightSnapshot,
            technique: technique
        )
    }

    /// Griff, Sauberkeit, Band und Weste (CA-04, CA-06 bis CA-08). Setzen schreibt alle Felder zurück;
    /// die kg von Band und Weste stehen in den Messwerten (`assistWeight`, `addedWeight`).
    var technique: SetTechnique {
        get {
            SetTechnique(
                grip: gripRaw.flatMap(Grip.init(rawValue:)),
                quality: repQualityRaw.flatMap(RepQuality.init(rawValue:)) ?? .clean,
                band: bandRaw.flatMap(ResistanceBand.init(rawValue:)),
                wornLoad: wornLoadRaw.flatMap(WornLoadKind.init(rawValue:))
            )
        }
        set {
            gripRaw = newValue.grip?.rawValue
            repQualityRaw = newValue.quality == .clean ? nil : newValue.quality.rawValue
            bandRaw = newValue.band?.rawValue
            wornLoadRaw = newValue.wornLoad?.rawValue
        }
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

public extension Workout {
    /// Echte Pausen aus den Haken-Zeitpunkten; je Satzgruppe zählt Jonathans erster Satz.
    var restStatistics: RestStatistics? {
        let completions = orderedExercises.flatMap(\.setGroups).compactMap { group -> RestStatistics.Completion? in
            guard let set = group.userSets.first, let date = set.completedAt else { return nil }
            return RestStatistics.Completion(date: date, reps: set.reps)
        }
        return RestStatistics(completions: completions)
    }
}

public extension SetGroup {
    /// Linker und rechter Satz einer einseitigen Übung ohne Partnersatz (WO-08); sonst `nil`.
    var unilateralPair: (left: SetEntry, right: SetEntry)? {
        guard sets.count == 2, let left = set(for: .left), let right = set(for: .right) else { return nil }
        return (left, right)
    }
}

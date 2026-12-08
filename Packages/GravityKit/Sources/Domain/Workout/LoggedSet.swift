import Foundation

/// Ein abgehakter Satz als Werte-Typ, z. B. für Zusammenfassungen und spätere Engines.
public struct LoggedSet: Hashable, Sendable {
    public var kind: ExerciseKind
    public var type: SetType
    public var side: SetSide
    public var participant: SetParticipant
    public var values: SetValues
    /// Körpergewicht in kg zum Zeitpunkt des Satzes (WO-09).
    public var bodyweight: Double?
    /// Griff, Sauberkeit, Band und Weste (CA-04, CA-06 bis CA-08).
    public var technique: SetTechnique

    public init(
        kind: ExerciseKind,
        type: SetType = .working,
        side: SetSide = .both,
        participant: SetParticipant = .user,
        values: SetValues,
        bodyweight: Double? = nil,
        technique: SetTechnique = .standard
    ) {
        self.kind = kind
        self.type = type
        self.side = side
        self.participant = participant
        self.values = values
        self.bodyweight = bodyweight
        self.technique = technique
    }

    /// Zählt für Jonathans Statistik und das Arbeitsvolumen (WO-07, WO-17).
    public var countsTowardStatistics: Bool {
        participant.countsTowardStatistics && type.countsTowardWorkingVolume
    }

    /// Zählt als Bestleistung bzw. für eine Skill-Stufe: gezählt und sauber ausgeführt (CA-08).
    public var countsForRecords: Bool {
        countsTowardStatistics && technique.quality.countsForRecords
    }
}

/// Kennzahlen eines Trainings für die Zusammenfassung (WO-20).
public struct WorkoutTotals: Hashable, Sendable {
    /// Abgehakte Arbeitssätze (ohne Aufwärmsätze und Partner). Links und rechts zählen einzeln.
    public let workingSets: Int
    /// Arbeitsvolumen in kg.
    public let volume: Double
    public let cardioSeconds: Double
    public let cardioMeters: Double

    public init(sets: [LoggedSet]) {
        let counted = sets.filter(\.countsTowardStatistics)
        workingSets = counted.count
        volume = counted.reduce(0) { total, set in
            total + (SetLoad.volume(kind: set.kind, values: set.values, bodyweight: set.bodyweight) ?? 0)
        }
        let cardio = sets.filter { $0.kind == .cardio && $0.participant.countsTowardStatistics }
        cardioSeconds = cardio.reduce(0) { $0 + ($1.values.durationSeconds ?? 0) }
        cardioMeters = cardio.reduce(0) { $0 + ($1.values.distanceMeters ?? 0) }
    }
}

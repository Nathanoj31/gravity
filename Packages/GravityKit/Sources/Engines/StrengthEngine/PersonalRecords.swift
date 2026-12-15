import Domain
import Foundation

/// Arten von Bestleistungen (AN-03).
public enum PersonalRecordKind: String, CaseIterable, Hashable, Sendable {
    case heaviestWeight
    case mostReps
    case bestSetVolume
    case bestSessionVolume
    case bestOneRepMax
    /// Längstes Halten bei Zeit-Übungen wie Front Lever oder L-Sit (CA-02).
    case longestHold

    public var displayName: String {
        switch self {
        case .heaviestWeight: "Schwerstes Gewicht"
        case .mostReps: "Meiste Wdh."
        case .bestSetVolume: "Bestes Satzvolumen"
        case .bestSessionVolume: "Bestes Einheitsvolumen"
        case .bestOneRepMax: "Bestes geschätztes 1RM"
        case .longestHold: "Längstes Halten"
        }
    }
}

/// Bestleistungen einer Übung, alle Gewichte normiert auf die Referenz-Variante.
///
/// Es zählen nur saubere Sätze (CA-08). Bei Körpergewichtsübungen ist das Gewicht die Gesamtlast
/// aus Körpergewicht, Zusatz und Unterstützung (CA-03).
public struct PersonalRecords: Hashable, Sendable {
    public var heaviestWeight: Double?
    /// Meiste Wdh. je Gewicht (AN-03 „meiste Wdh. je Gewicht“).
    public var mostRepsByWeight: [Double: Int] = [:]
    public var bestSetVolume: Double?
    public var bestSessionVolume: Double?
    public var bestOneRepMax: Double?
    /// Längste Haltezeit in Sekunden.
    public var longestHold: Double?

    public init() {}

    public var isEmpty: Bool {
        self == Self()
    }

    /// Größte Wdh.-Zahl über alle Gewichte.
    public var mostReps: Int? {
        mostRepsByWeight.values.max()
    }
}

/// Ermittelt Bestleistungen aus dem Verlauf und erkennt neue im aktuellen Training (WO-19, WO-20).
///
/// Griffvarianten führen getrennte Bestleistungen (CA-07): `records(in:grip:)` wertet nur Sätze mit
/// diesem Griff aus, `nil` steht für den Standardgriff.
public struct PersonalRecordFinder: Sendable {
    public var oneRepMax: OneRepMax

    public init(oneRepMax: OneRepMax = OneRepMax()) {
        self.oneRepMax = oneRepMax
    }

    public func records(in sessions: [ExerciseSession], grip: Grip? = nil) -> PersonalRecords {
        sessions.reduce(into: PersonalRecords()) { records, session in
            merge(session, grip: grip, into: &records)
        }
    }

    /// Bestleistungen je Griff; nur Griffe mit mindestens einem gewerteten Satz.
    public func recordsByGrip(in sessions: [ExerciseSession]) -> [Grip?: PersonalRecords] {
        var result: [Grip?: PersonalRecords] = [:]
        for grip in Self.grips(in: sessions) {
            let records = records(in: sessions, grip: grip)
            if !records.isEmpty { result[grip] = records }
        }
        return result
    }

    /// Welche Bestleistungen `session` gegenüber dem bisherigen Verlauf neu aufstellt, je Griff verglichen.
    /// Ohne Verlauf mit demselben Griff gibt es keine Bestleistung, damit das erste Training nicht alles „feiert“.
    public func newRecords(in session: ExerciseSession, history: [ExerciseSession]) -> Set<PersonalRecordKind> {
        Self.grips(in: [session]).reduce(into: Set<PersonalRecordKind>()) { result, grip in
            result.formUnion(newRecords(in: session, history: history, grip: grip))
        }
    }

    private func newRecords(in session: ExerciseSession, history: [ExerciseSession], grip: Grip?) -> Set<PersonalRecordKind> {
        let before = records(in: history, grip: grip)
        guard !before.isEmpty else { return [] }
        let current = records(in: [session], grip: grip)
        var result = Set<PersonalRecordKind>()
        if Self.isBetter(current.heaviestWeight, than: before.heaviestWeight) { result.insert(.heaviestWeight) }
        if Self.isBetter(current.bestSetVolume, than: before.bestSetVolume) { result.insert(.bestSetVolume) }
        if Self.isBetter(current.bestSessionVolume, than: before.bestSessionVolume) { result.insert(.bestSessionVolume) }
        if Self.isBetter(current.bestOneRepMax, than: before.bestOneRepMax) { result.insert(.bestOneRepMax) }
        if Self.isBetter(current.longestHold, than: before.longestHold) { result.insert(.longestHold) }
        let moreReps = current.mostRepsByWeight.contains { weight, reps in
            guard let previous = before.mostRepsByWeight[weight] else { return false }
            return reps > previous
        }
        if moreReps { result.insert(.mostReps) }
        return result
    }

    private func merge(_ session: ExerciseSession, grip: Grip?, into records: inout PersonalRecords) {
        let sets = session.recordSets.filter { $0.technique.grip == grip }
        for set in sets {
            if set.kind == .duration, let seconds = set.values.durationSeconds, seconds > 0 {
                records.longestHold = Self.maximum(records.longestHold, seconds)
            }
            guard let weight = session.normalizedWeight(of: set) else { continue }
            records.heaviestWeight = Self.maximum(records.heaviestWeight, weight)
            guard let reps = set.values.reps, reps > 0 else { continue }
            let key = (weight * 100).rounded() / 100
            records.mostRepsByWeight[key] = max(records.mostRepsByWeight[key] ?? 0, reps)
            records.bestSetVolume = Self.maximum(
                records.bestSetVolume, weight * Double(reps) * SetLoad.volumeFactor(kind: set.kind, values: set.values)
            )
            if let estimate = oneRepMax.estimate(weight: weight, reps: reps) {
                records.bestOneRepMax = Self.maximum(records.bestOneRepMax, estimate)
            }
        }
        let volume = sets.reduce(0) { total, set in
            guard let weight = session.normalizedWeight(of: set), let reps = set.values.reps else { return total }
            return total + weight * Double(reps) * SetLoad.volumeFactor(kind: set.kind, values: set.values)
        }
        if volume > 0 {
            records.bestSessionVolume = Self.maximum(records.bestSessionVolume, volume)
        }
    }

    /// Griffe, die in den Einheiten vorkommen (gewertete Sätze), Standardgriff zuerst.
    private static func grips(in sessions: [ExerciseSession]) -> [Grip?] {
        let used = Set(sessions.flatMap(\.recordSets).map(\.technique.grip))
        let all: [Grip?] = [nil] + Grip.allCases.map { $0 }
        return all.filter { used.contains($0) }
    }

    private static func maximum(_ current: Double?, _ candidate: Double) -> Double {
        max(current ?? candidate, candidate)
    }

    /// Kleine Rundungsunterschiede zählen nicht als Bestleistung.
    private static func isBetter(_ value: Double?, than previous: Double?) -> Bool {
        guard let value else { return false }
        guard let previous else { return true }
        return value > previous + 0.001
    }
}

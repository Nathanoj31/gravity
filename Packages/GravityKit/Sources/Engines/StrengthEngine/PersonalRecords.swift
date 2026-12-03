import Domain
import Foundation

/// Arten von Bestleistungen (AN-03).
public enum PersonalRecordKind: String, CaseIterable, Hashable, Sendable {
    case heaviestWeight
    case mostReps
    case bestSetVolume
    case bestSessionVolume
    case bestOneRepMax

    public var displayName: String {
        switch self {
        case .heaviestWeight: "Schwerstes Gewicht"
        case .mostReps: "Meiste Wdh."
        case .bestSetVolume: "Bestes Satzvolumen"
        case .bestSessionVolume: "Bestes Einheitsvolumen"
        case .bestOneRepMax: "Bestes geschätztes 1RM"
        }
    }
}

/// Bestleistungen einer Übung, alle Gewichte normiert auf die Referenz-Variante.
public struct PersonalRecords: Hashable, Sendable {
    public var heaviestWeight: Double?
    /// Meiste Wdh. je Gewicht (AN-03 „meiste Wdh. je Gewicht“).
    public var mostRepsByWeight: [Double: Int] = [:]
    public var bestSetVolume: Double?
    public var bestSessionVolume: Double?
    public var bestOneRepMax: Double?

    public init() {}

    /// Größte Wdh.-Zahl über alle Gewichte.
    public var mostReps: Int? {
        mostRepsByWeight.values.max()
    }
}

/// Ermittelt Bestleistungen aus dem Verlauf und erkennt neue im aktuellen Training (WO-19, WO-20).
public struct PersonalRecordFinder: Sendable {
    public var oneRepMax: OneRepMax

    public init(oneRepMax: OneRepMax = OneRepMax()) {
        self.oneRepMax = oneRepMax
    }

    public func records(in sessions: [ExerciseSession]) -> PersonalRecords {
        sessions.reduce(into: PersonalRecords()) { records, session in
            merge(session, into: &records)
        }
    }

    /// Welche Bestleistungen `session` gegenüber dem bisherigen Verlauf neu aufstellt.
    /// Ohne Verlauf gibt es keine Bestleistung, damit das erste Training nicht alles „feiert“.
    public func newRecords(in session: ExerciseSession, history: [ExerciseSession]) -> Set<PersonalRecordKind> {
        guard !history.isEmpty else { return [] }
        let before = records(in: history)
        let current = records(in: [session])
        var result = Set<PersonalRecordKind>()
        if Self.isBetter(current.heaviestWeight, than: before.heaviestWeight) { result.insert(.heaviestWeight) }
        if Self.isBetter(current.bestSetVolume, than: before.bestSetVolume) { result.insert(.bestSetVolume) }
        if Self.isBetter(current.bestSessionVolume, than: before.bestSessionVolume) { result.insert(.bestSessionVolume) }
        if Self.isBetter(current.bestOneRepMax, than: before.bestOneRepMax) { result.insert(.bestOneRepMax) }
        let moreReps = current.mostRepsByWeight.contains { weight, reps in
            guard let previous = before.mostRepsByWeight[weight] else { return false }
            return reps > previous
        }
        if moreReps { result.insert(.mostReps) }
        return result
    }

    private func merge(_ session: ExerciseSession, into records: inout PersonalRecords) {
        for set in session.countedSets {
            guard let weight = session.normalizedWeight(of: set) else { continue }
            records.heaviestWeight = Self.maximum(records.heaviestWeight, weight)
            guard let reps = set.values.reps, reps > 0 else { continue }
            let key = (weight * 100).rounded() / 100
            records.mostRepsByWeight[key] = max(records.mostRepsByWeight[key] ?? 0, reps)
            records.bestSetVolume = Self.maximum(records.bestSetVolume, weight * Double(reps))
            if let estimate = oneRepMax.estimate(weight: weight, reps: reps) {
                records.bestOneRepMax = Self.maximum(records.bestOneRepMax, estimate)
            }
        }
        let volume = session.volume
        if volume > 0 {
            records.bestSessionVolume = Self.maximum(records.bestSessionVolume, volume)
        }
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

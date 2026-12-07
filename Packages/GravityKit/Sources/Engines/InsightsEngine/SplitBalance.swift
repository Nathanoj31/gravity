import Domain
import Foundation

/// Bewegungsmuster für die Muskel-Balance: Drücken, Ziehen, Beine, Rumpf.
public enum MovementPattern: String, CaseIterable, Sendable {
    case push
    case pull
    case legs
    case core

    public var title: String {
        switch self {
        case .push: "Push"
        case .pull: "Pull"
        case .legs: "Beine"
        case .core: "Rumpf"
        }
    }

    public init(_ muscle: MuscleGroup) {
        switch muscle {
        case .chest, .frontDelts, .sideDelts, .triceps: self = .push
        case .lats, .upperBack, .rearDelts, .biceps, .forearms: self = .pull
        case .quads, .hamstrings, .glutes, .calves, .adductors, .abductors: self = .legs
        case .abs, .lowerBack: self = .core
        }
    }
}

/// Verteilung der Arbeitssätze auf Push, Pull, Beine und Rumpf (gewichtete Sätze wie bei „Sätze pro Muskel“).
public struct SplitBalance: Hashable, Sendable {
    /// Sätze je Muster.
    public var sets: [MovementPattern: Double]

    public init(setsPerMuscle: [MuscleGroup: Double]) {
        sets = setsPerMuscle.reduce(into: [:]) { result, entry in
            result[MovementPattern(entry.key), default: 0] += entry.value
        }
    }

    public var total: Double {
        sets.values.reduce(0, +)
    }

    /// Anteil eines Musters zwischen 0 und 1.
    public func share(of pattern: MovementPattern) -> Double {
        total > 0 ? (sets[pattern] ?? 0) / total : 0
    }

    /// Verhältnis Push zu Pull; `nil`, solange eines von beiden fehlt.
    public var pushPullRatio: Double? {
        guard let push = sets[.push], let pull = sets[.pull], push > 0, pull > 0 else { return nil }
        return push / pull
    }
}

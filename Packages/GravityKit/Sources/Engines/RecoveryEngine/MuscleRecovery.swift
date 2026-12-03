import Domain
import Foundation

/// Belastung eines Muskels durch einen Satz.
public struct MuscleStimulus: Hashable, Sendable {
    public var date: Date
    public var muscle: MuscleGroup
    public var role: MuscleRole
    public var rir: Int?

    public init(date: Date, muscle: MuscleGroup, role: MuscleRole, rir: Int?) {
        self.date = date
        self.muscle = muscle
        self.role = role
        self.rir = rir
    }
}

/// Erholungsstand eines Muskels.
public struct RecoveryStatus: Hashable, Sendable {
    /// 0–100.
    public var percent: Double
    /// Auf 10er gerundet für die Segmentanzeige (0–10 Segmente).
    public var segments: Int
    /// Zeitpunkt, ab dem der Muskel wieder voll erholt ist (`nil`, wenn er es schon ist).
    public var fullyRecoveredAt: Date?

    public static let recovered = RecoveryStatus(percent: 100, segments: 10, fullyRecoveredAt: nil)
}

/// Muskelregeneration (requirements.md 4.3).
///
/// - Belastung je Satz = 1,0 (primär) bzw. 0,5 (sekundär) × Intensitätsfaktor aus dem RIR.
/// - Jede Einheit erzeugt Ermüdung, die linear über die Erholungszeit abklingt. Die Erholungszeit
///   hängt von der Muskelgröße ab und wächst mit der Belastung der Einheit.
/// - Ermüdung der Einheiten addiert sich; `% erholt = 100 × (1 − Ermüdung)`.
public struct RecoveryModel: Sendable {
    public var smallMuscleHours: Double
    public var largeMuscleHours: Double
    /// Belastung, ab der ein Muskel direkt nach dem Training als völlig ermüdet gilt.
    public var fullFatigueLoad: Double
    /// Zusätzliche Erholungszeit je Belastungspunkt über `fullFatigueLoad`, als Anteil der Basiszeit.
    public var extraTimePerLoad: Double
    /// Erholungszeit wächst höchstens auf dieses Vielfache der Basiszeit.
    public var maximumTimeFactor: Double

    public init(
        smallMuscleHours: Double = 48,
        largeMuscleHours: Double = 72,
        fullFatigueLoad: Double = 6,
        extraTimePerLoad: Double = 0.08,
        maximumTimeFactor: Double = 1.75
    ) {
        self.smallMuscleHours = smallMuscleHours
        self.largeMuscleHours = largeMuscleHours
        self.fullFatigueLoad = fullFatigueLoad
        self.extraTimePerLoad = extraTimePerLoad
        self.maximumTimeFactor = maximumTimeFactor
    }

    public func intensity(rir: Int?) -> Double {
        switch rir {
        case .none: 1.0
        case .some(0): 1.2
        case .some(1...2): 1.0
        case .some: 0.7
        }
    }

    public func load(of stimulus: MuscleStimulus) -> Double {
        stimulus.role.volumeFactor * intensity(rir: stimulus.rir)
    }

    public func baseHours(for muscle: MuscleGroup) -> Double {
        muscle.size == .large ? largeMuscleHours : smallMuscleHours
    }

    /// Erholungszeit einer Einheit mit der Belastung `load`.
    public func recoveryHours(for muscle: MuscleGroup, load: Double) -> Double {
        let factor = 1 + max(load - fullFatigueLoad, 0) * extraTimePerLoad
        return baseHours(for: muscle) * min(factor, maximumTimeFactor)
    }

    /// Erholung aller Muskeln zum Zeitpunkt `now`. Muskeln ohne Belastung sind voll erholt.
    public func status(stimuli: [MuscleStimulus], now: Date, calendar: Calendar = .current) -> [MuscleGroup: RecoveryStatus] {
        // Sätze eines Muskels am selben Tag bilden eine Einheit.
        let sessions = Dictionary(grouping: stimuli.filter { $0.date <= now }) { stimulus in
            SessionKey(muscle: stimulus.muscle, day: calendar.startOfDay(for: stimulus.date))
        }
        var fatigue: [MuscleGroup: Double] = [:]
        var recoveredAt: [MuscleGroup: Date] = [:]
        for (key, sets) in sessions {
            let load = sets.reduce(0) { $0 + self.load(of: $1) }
            let end = sets.map(\.date).max() ?? key.day
            let hours = recoveryHours(for: key.muscle, load: load)
            let elapsed = now.timeIntervalSince(end) / 3_600
            guard elapsed < hours else { continue }
            let initial = min(load / fullFatigueLoad, 1)
            fatigue[key.muscle, default: 0] += initial * (1 - elapsed / hours)
            let done = end.addingTimeInterval(hours * 3_600)
            recoveredAt[key.muscle] = max(recoveredAt[key.muscle] ?? done, done)
        }
        return Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { muscle in
            guard let value = fatigue[muscle] else { return (muscle, .recovered) }
            let percent = (1 - min(value, 1)) * 100
            let status = RecoveryStatus(
                percent: percent,
                segments: Int((percent / 10).rounded()),
                fullyRecoveredAt: recoveredAt[muscle]
            )
            return (muscle, status)
        })
    }

    private struct SessionKey: Hashable {
        let muscle: MuscleGroup
        let day: Date
    }
}

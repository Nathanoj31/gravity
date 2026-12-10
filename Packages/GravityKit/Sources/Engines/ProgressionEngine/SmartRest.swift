import Domain

/// Wie schwer eine Übung für die Pausenlänge zählt (WO-12).
public enum ExerciseDemand: Hashable, Sendable {
    case heavyCompound
    case compound
    case isolation
    case cardio

    /// Einschätzung aus Typ, Gerät und Zahl der primären Muskeln.
    public static func classify(kind: ExerciseKind, equipment: Equipment, primaryMuscles: [MuscleGroup]) -> ExerciseDemand {
        if kind == .cardio || kind == .duration { return .cardio }
        let largeMuscles = primaryMuscles.filter { $0.size == .large }.count
        if primaryMuscles.count >= 2 || largeMuscles >= 1 {
            return equipment == .barbell && largeMuscles >= 1 ? .heavyCompound : .compound
        }
        return .isolation
    }
}

/// Wie hart ein abgehakter Satz war, für die Pausenlänge (WO-12).
public struct SetIntensity: Hashable, Sendable {
    public var reps: Int?
    public var rir: Int?

    public init(reps: Int? = nil, rir: Int? = nil) {
        self.reps = reps
        self.rir = rir
    }

    /// Bis zu so vielen Wdh. gilt ein Satz einer Grundübung als schwer.
    public static let heavyRepLimit = 5

    /// Schwer: Grundübung mit höchstens 5 Wdh. oder ein Satz bis zum Versagen (RIR 0).
    func isHard(demand: ExerciseDemand, type: SetType) -> Bool {
        if type == .failure || rir == 0 { return true }
        guard demand == .heavyCompound || demand == .compound, let reps, reps > 0 else { return false }
        return reps <= Self.heavyRepLimit
    }
}

/// Smarte Satzpausen (WO-12): Standardpause nach Übungsart und Satztyp, im Supersatz keine Pause.
/// Schwere Sätze (wenige Wdh. oder bis zum Versagen) bekommen `hardSetBonusSeconds` dazu,
/// außer die Pause ist fest im Plan eingestellt.
public struct SmartRestPolicy: Hashable, Sendable {
    public var heavyCompoundSeconds: Int
    public var compoundSeconds: Int
    public var isolationSeconds: Int
    public var cardioSeconds: Int
    public var warmupSeconds: Int
    /// Nach einem Dropset geht es meist direkt weiter.
    public var dropSetSeconds: Int
    /// Zuschlag nach einem schweren Satz (`SetIntensity.isHard`).
    public var hardSetBonusSeconds: Int

    public init(
        heavyCompoundSeconds: Int = 180,
        compoundSeconds: Int = 120,
        isolationSeconds: Int = 90,
        cardioSeconds: Int = 60,
        warmupSeconds: Int = 60,
        dropSetSeconds: Int = 15,
        hardSetBonusSeconds: Int = 30
    ) {
        self.heavyCompoundSeconds = heavyCompoundSeconds
        self.compoundSeconds = compoundSeconds
        self.isolationSeconds = isolationSeconds
        self.cardioSeconds = cardioSeconds
        self.warmupSeconds = warmupSeconds
        self.dropSetSeconds = dropSetSeconds
        self.hardSetBonusSeconds = hardSetBonusSeconds
    }

    /// Pause in Sekunden oder `nil` für keine Pause.
    /// - Parameters:
    ///   - exerciseDefault: an der Übung oder im Plan hinterlegte Pause; hat Vorrang vor der Übungsart.
    ///   - intensity: Wdh. und RIR des Satzes; schwere Sätze bekommen den Zuschlag.
    ///   - isFixed: Pause fest im Plan eingestellt: dann gilt sie genau so, ohne Zuschlag.
    public func restSeconds(
        after type: SetType,
        demand: ExerciseDemand,
        exerciseDefault: Int?,
        continuesSuperset: Bool,
        intensity: SetIntensity = SetIntensity(),
        isFixed: Bool = false
    ) -> Int? {
        if continuesSuperset { return nil }
        switch type {
        case .warmup: return warmupSeconds
        case .drop: return dropSetSeconds
        case .working, .failure, .maxTest: break
        }
        let base = exerciseDefault ?? standardSeconds(for: demand)
        guard !isFixed, demand != .cardio, intensity.isHard(demand: demand, type: type) else { return base }
        return base + hardSetBonusSeconds
    }

    /// Standardpause einer Übungsart, wenn nichts anderes hinterlegt ist.
    public func standardSeconds(for demand: ExerciseDemand) -> Int {
        switch demand {
        case .heavyCompound: heavyCompoundSeconds
        case .compound: compoundSeconds
        case .isolation: isolationSeconds
        case .cardio: cardioSeconds
        }
    }
}

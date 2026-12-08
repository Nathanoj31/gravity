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

/// Smarte Satzpausen (WO-12): Standardpause nach Übungsart und Satztyp, im Supersatz keine Pause.
public struct SmartRestPolicy: Hashable, Sendable {
    public var heavyCompoundSeconds: Int
    public var compoundSeconds: Int
    public var isolationSeconds: Int
    public var cardioSeconds: Int
    public var warmupSeconds: Int
    /// Nach einem Dropset geht es meist direkt weiter.
    public var dropSetSeconds: Int

    public init(
        heavyCompoundSeconds: Int = 180,
        compoundSeconds: Int = 120,
        isolationSeconds: Int = 90,
        cardioSeconds: Int = 60,
        warmupSeconds: Int = 60,
        dropSetSeconds: Int = 15
    ) {
        self.heavyCompoundSeconds = heavyCompoundSeconds
        self.compoundSeconds = compoundSeconds
        self.isolationSeconds = isolationSeconds
        self.cardioSeconds = cardioSeconds
        self.warmupSeconds = warmupSeconds
        self.dropSetSeconds = dropSetSeconds
    }

    /// Pause in Sekunden oder `nil` für keine Pause.
    /// - Parameter exerciseDefault: an der Übung oder im Plan hinterlegte Pause; hat Vorrang.
    public func restSeconds(
        after type: SetType,
        demand: ExerciseDemand,
        exerciseDefault: Int?,
        continuesSuperset: Bool
    ) -> Int? {
        if continuesSuperset { return nil }
        switch type {
        case .warmup: return warmupSeconds
        case .drop: return dropSetSeconds
        case .working, .failure, .maxTest: break
        }
        if let exerciseDefault { return exerciseDefault }
        switch demand {
        case .heavyCompound: return heavyCompoundSeconds
        case .compound: return compoundSeconds
        case .isolation: return isolationSeconds
        case .cardio: return cardioSeconds
        }
    }
}

import Domain

/// Ein Aufwärmsatz.
public struct WarmupSet: Hashable, Sendable {
    public var weight: Double
    public var reps: Int

    public init(weight: Double, reps: Int) {
        self.weight = weight
        self.reps = reps
    }
}

/// Aufwärm-Schema: Anteil vom Arbeitsgewicht und Wdh. je Stufe (requirements.md 4.5).
///
/// Bewusst kurz: höchstens zwei Aufwärmsätze, damit das Aufwärmen nicht länger dauert als nötig.
public struct WarmupScheme: Hashable, Sendable {
    public struct Step: Hashable, Sendable {
        public var percent: Double
        public var reps: Int

        public init(percent: Double, reps: Int) {
            self.percent = percent
            self.reps = reps
        }
    }

    public var steps: [Step]

    public init(steps: [Step]) {
        self.steps = steps
    }

    /// Grundübungen: 50 % × 8 und 75 % × 4.
    public static let twoSets = WarmupScheme(steps: [Step(percent: 0.5, reps: 8), Step(percent: 0.75, reps: 4)])

    /// Isolationsübungen: ein Satz mit 60 % × 8.
    public static let oneSet = WarmupScheme(steps: [Step(percent: 0.6, reps: 8)])
}

/// Aufwärm-Rechner (requirements.md 4.5).
public struct WarmupCalculator: Sendable {
    public init() {}

    /// Passendes Schema: Grundübungen bekommen zwei Aufwärmsätze, Isolationsübungen einen.
    public func scheme(for demand: ExerciseDemand) -> WarmupScheme {
        switch demand {
        case .heavyCompound, .compound: .twoSets
        case .isolation, .cardio: .oneSet
        }
    }

    /// Aufwärmsätze für Stangen und plate-loaded Geräte: auf verfügbare Scheiben gerundet.
    public func sets(workingWeight: Double, scheme: WarmupScheme, plates: PlateCalculator) -> [WarmupSet] {
        build(workingWeight: workingWeight, scheme: scheme) { plates.nearestWeight(to: $0) }
    }

    /// Aufwärmsätze für Maschinen und Kurzhanteln: auf den Gerätschritt gerundet.
    public func sets(workingWeight: Double, scheme: WarmupScheme, weightStep: Double) -> [WarmupSet] {
        build(workingWeight: workingWeight, scheme: scheme) { WeightRounding.round($0, step: weightStep) }
    }

    private func build(workingWeight: Double, scheme: WarmupScheme, round: (Double) -> Double) -> [WarmupSet] {
        var result: [WarmupSet] = []
        for step in scheme.steps {
            let weight = round(workingWeight * step.percent)
            // Doppelte Stufen und Stufen ab Arbeitsgewicht weglassen.
            let previous = result.last?.weight ?? 0
            guard weight > 0, weight < workingWeight, weight > previous else { continue }
            result.append(WarmupSet(weight: weight, reps: step.reps))
        }
        return result
    }
}

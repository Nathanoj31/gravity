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
public struct WarmupScheme: Hashable, Sendable {
    public struct Step: Hashable, Sendable {
        public var percent: Double
        public var reps: Int

        public init(percent: Double, reps: Int) {
            self.percent = percent
            self.reps = reps
        }
    }

    /// Mit leerer Stange beginnen (Langhantel).
    public var startsWithEmptyBar: Bool
    public var emptyBarReps: Int
    public var steps: [Step]

    public init(startsWithEmptyBar: Bool, emptyBarReps: Int = 10, steps: [Step]) {
        self.startsWithEmptyBar = startsWithEmptyBar
        self.emptyBarReps = emptyBarReps
        self.steps = steps
    }

    /// Langhantel-Grundübungen: leere Stange × 10, 40 % × 8, 60 % × 5, 80 % × 3.
    public static let barbell = WarmupScheme(
        startsWithEmptyBar: true,
        steps: [Step(percent: 0.4, reps: 8), Step(percent: 0.6, reps: 5), Step(percent: 0.8, reps: 3)]
    )

    /// Maschinen und Isolationsübungen: 50 % und 75 %.
    public static let machine = WarmupScheme(
        startsWithEmptyBar: false,
        steps: [Step(percent: 0.5, reps: 10), Step(percent: 0.75, reps: 5)]
    )
}

/// Aufwärm-Rechner (requirements.md 4.5).
public struct WarmupCalculator: Sendable {
    public init() {}

    /// Passendes Standard-Schema für ein Gerät.
    public func scheme(for equipment: Equipment) -> WarmupScheme {
        switch equipment {
        case .barbell, .plateLoaded: .barbell
        default: .machine
        }
    }

    /// Aufwärmsätze für Stangen: auf verfügbare Scheiben gerundet.
    public func sets(workingWeight: Double, scheme: WarmupScheme, plates: PlateCalculator) -> [WarmupSet] {
        build(workingWeight: workingWeight, scheme: scheme, emptyBar: plates.barWeight) { plates.nearestWeight(to: $0) }
    }

    /// Aufwärmsätze für Maschinen und Kurzhanteln: auf den Gerätschritt gerundet.
    public func sets(workingWeight: Double, scheme: WarmupScheme, weightStep: Double) -> [WarmupSet] {
        build(workingWeight: workingWeight, scheme: scheme, emptyBar: nil) { WeightRounding.round($0, step: weightStep) }
    }

    private func build(
        workingWeight: Double,
        scheme: WarmupScheme,
        emptyBar: Double?,
        round: (Double) -> Double
    ) -> [WarmupSet] {
        var result: [WarmupSet] = []
        if scheme.startsWithEmptyBar, let emptyBar, emptyBar > 0, emptyBar < workingWeight {
            result.append(WarmupSet(weight: emptyBar, reps: scheme.emptyBarReps))
        }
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

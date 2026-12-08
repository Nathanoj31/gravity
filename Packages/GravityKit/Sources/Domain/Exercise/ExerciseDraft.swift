import Foundation

/// Eingaben zum Anlegen oder Bearbeiten einer Übung (EX-01, EX-03, EX-11).
public struct ExerciseDraft: Hashable, Sendable {
    public var name: String
    public var kind: ExerciseKind
    public var equipment: Equipment
    public var isUnilateral: Bool
    public var primaryMuscles: Set<MuscleGroup>
    public var secondaryMuscles: Set<MuscleGroup>
    /// Standardpause in Sekunden; `nil` nutzt den App-Standard.
    public var restSeconds: Int?

    public init(
        name: String = "",
        kind: ExerciseKind = .weightReps,
        equipment: Equipment = .barbell,
        isUnilateral: Bool = false,
        primaryMuscles: Set<MuscleGroup> = [],
        secondaryMuscles: Set<MuscleGroup> = [],
        restSeconds: Int? = nil
    ) {
        self.name = name
        self.kind = kind
        self.equipment = equipment
        self.isUnilateral = isUnilateral
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.restSeconds = restSeconds
    }

    public var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isValid: Bool {
        !trimmedName.isEmpty
    }
}

/// Eingaben für eine Geräte-Variante (EX-05, EX-07).
public struct VariantDraft: Hashable, Sendable {
    public var name: String
    public var equipment: Equipment
    /// Kleinster Gewichtsschritt in kg.
    public var weightStep: Double
    /// Stangengewicht in kg bei Langhantel und plate-loaded Geräten.
    public var barWeight: Double?
    public var isPlateLoaded: Bool
    /// Kleinstes und größtes Gewicht am Steckgewicht; beide `nil` = kein fester Bereich.
    public var minimumWeight: Double?
    public var maximumWeight: Double?
    /// Zusatzgewicht, das sich auf jede Stufe stecken lässt (z. B. 2,5 kg Magnetscheibe).
    public var addOnWeight: Double?
    /// Eigene Gewichtsliste für unregelmäßige Steckgewichte; leer = Bereich bzw. Schritt gilt.
    public var customWeights: [Double]
    /// Einstellungen am Gerät wie Sitz oder Lehne (EX-12).
    public var machineSettings: MachineSettings

    public init(
        name: String = "",
        equipment: Equipment = .machine,
        weightStep: Double = 2.5,
        barWeight: Double? = nil,
        isPlateLoaded: Bool = false,
        minimumWeight: Double? = nil,
        maximumWeight: Double? = nil,
        addOnWeight: Double? = nil,
        customWeights: [Double] = [],
        machineSettings: MachineSettings = MachineSettings()
    ) {
        self.name = name
        self.equipment = equipment
        self.weightStep = weightStep
        self.barWeight = barWeight
        self.isPlateLoaded = isPlateLoaded
        self.minimumWeight = minimumWeight
        self.maximumWeight = maximumWeight
        self.addOnWeight = addOnWeight
        self.customWeights = customWeights
        self.machineSettings = machineSettings
    }

    /// Gewichte, die das Gerät damit hat. Scheiben kommen aus den Einstellungen (SE-03).
    public func availableWeights(plates: [(weight: Double, pairs: Int)]) -> AvailableWeights {
        if !customWeights.isEmpty {
            return .list(customWeights, addOn: addOnWeight)
        }
        if isPlateLoaded {
            return .plates(base: barWeight ?? 0, plates: plates)
        }
        if let minimumWeight, let maximumWeight, maximumWeight > minimumWeight {
            return .stack(minimum: minimumWeight, maximum: maximumWeight, step: weightStep, addOn: addOnWeight)
        }
        return .continuous(step: weightStep)
    }

    public var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isValid: Bool {
        !trimmedName.isEmpty && weightStep > 0
    }
}

public extension Equipment {
    /// Üblicher Gewichtsschritt in kg, solange kein Gerät mit eigenem Schritt gewählt ist.
    var defaultWeightStep: Double {
        switch self {
        case .barbell, .plateLoaded, .cable: 2.5
        case .dumbbell, .kettlebell: 2
        case .machine: 5
        case .band, .bodyweight, .cardioMachine, .other: 2.5
        }
    }
}

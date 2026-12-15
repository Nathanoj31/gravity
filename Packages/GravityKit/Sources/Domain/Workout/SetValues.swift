/// Die Messwerte eines Satzes als schlanker Werte-Typ (EX-03, WO-03, WO-09, WO-10).
///
/// Welche Felder belegt sind, hängt vom Übungstyp ab. Gewichte in kg, Distanzen in m,
/// Geschwindigkeit in m/s. Engines und Vorschläge rechnen nur mit diesem Typ.
public struct SetValues: Hashable, Codable, Sendable {
    public var weight: Double?
    public var reps: Int?
    /// Reps in Reserve, 0–4 (4 bedeutet „4+“).
    public var rir: Int?
    public var addedWeight: Double?
    public var assistWeight: Double?
    public var durationSeconds: Double?
    public var distanceMeters: Double?
    /// Steigung in Prozent.
    public var incline: Double?
    public var speedMetersPerSecond: Double?
    public var watts: Double?
    public var level: Int?
    /// Teilwiederholungen nach den vollen Wdh., z. B. „8 + 2“. Zählen weder ins Volumen noch ins 1RM.
    public var partialReps: Int?
    /// Anzahl Hanteln, für die `weight` je Stück gilt: 2 = Kurzhanteln „je Hand“ (2 × 20 kg), `nil` = Gewicht gesamt.
    /// Zählt nur fürs Volumen; Gewicht, Vorschläge und Bestwerte bleiben beim eingetragenen Wert.
    public var implementCount: Int?

    public init(
        weight: Double? = nil,
        reps: Int? = nil,
        rir: Int? = nil,
        addedWeight: Double? = nil,
        assistWeight: Double? = nil,
        durationSeconds: Double? = nil,
        distanceMeters: Double? = nil
    ) {
        self.weight = weight
        self.reps = reps
        self.rir = rir
        self.addedWeight = addedWeight
        self.assistWeight = assistWeight
        self.durationSeconds = durationSeconds
        self.distanceMeters = distanceMeters
    }

    public static let empty = Self()

    /// Ob für den Übungstyp noch kein Hauptwert eingetragen ist.
    public func isEmpty(for kind: ExerciseKind) -> Bool {
        switch kind {
        case .weightReps: weight == nil && reps == nil
        case .bodyweight: reps == nil
        case .weightedBodyweight: addedWeight == nil && reps == nil
        case .assistedBodyweight: assistWeight == nil && reps == nil
        case .duration: durationSeconds == nil
        case .cardio: durationSeconds == nil && distanceMeters == nil
        }
    }

    /// Füllt leere Felder mit den Werten aus `fallback` („wie geplant erledigt“, WO-04).
    /// RIR wird nicht übernommen, weil es eine Bewertung genau dieses Satzes ist.
    public func filled(from fallback: Self) -> Self {
        var result = self
        result.weight = weight ?? fallback.weight
        result.reps = reps ?? fallback.reps
        result.addedWeight = addedWeight ?? fallback.addedWeight
        result.assistWeight = assistWeight ?? fallback.assistWeight
        result.durationSeconds = durationSeconds ?? fallback.durationSeconds
        result.distanceMeters = distanceMeters ?? fallback.distanceMeters
        result.incline = incline ?? fallback.incline
        result.speedMetersPerSecond = speedMetersPerSecond ?? fallback.speedMetersPerSecond
        result.watts = watts ?? fallback.watts
        result.level = level ?? fallback.level
        result.implementCount = implementCount ?? fallback.implementCount
        return result
    }

    /// Das Gewicht, das am Gerät eingestellt wird: Gewicht, Zusatzgewicht oder Unterstützung.
    public func load(for kind: ExerciseKind) -> Double? {
        switch kind {
        case .weightReps: weight
        case .weightedBodyweight: addedWeight
        case .assistedBodyweight: assistWeight
        case .bodyweight, .duration, .cardio: nil
        }
    }

    /// Leert das am Gerät eingestellte Gewicht (Gewicht, Zusatz oder Unterstützung).
    public mutating func clearLoad(for kind: ExerciseKind) {
        switch kind {
        case .weightReps: weight = nil
        case .weightedBodyweight: addedWeight = nil
        case .assistedBodyweight: assistWeight = nil
        case .bodyweight, .duration, .cardio: break
        }
    }

    /// Setzt das am Gerät eingestellte Gewicht; bei Übungen ohne Gewicht passiert nichts.
    public mutating func setLoad(_ load: Double, for kind: ExerciseKind) {
        switch kind {
        case .weightReps: weight = load
        case .weightedBodyweight: addedWeight = load
        case .assistedBodyweight: assistWeight = load
        case .bodyweight, .duration, .cardio: break
        }
    }
}

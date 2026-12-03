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
        return result
    }
}

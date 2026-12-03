/// Werte aus Apple Health für den Zeitraum eines Trainings (DA-03), z. B. von der Apple Watch.
public struct WorkoutHealthMetrics: Hashable, Sendable {
    /// Durchschnittliche Herzfrequenz in Schlägen pro Minute.
    public var averageHeartRate: Double?
    /// Höchste Herzfrequenz in Schlägen pro Minute.
    public var maximumHeartRate: Double?
    /// Aktive Energie in kcal.
    public var activeEnergy: Double?

    public init(averageHeartRate: Double? = nil, maximumHeartRate: Double? = nil, activeEnergy: Double? = nil) {
        self.averageHeartRate = averageHeartRate
        self.maximumHeartRate = maximumHeartRate
        self.activeEnergy = activeEnergy
    }

    public var isEmpty: Bool {
        averageHeartRate == nil && maximumHeartRate == nil && activeEnergy == nil
    }
}

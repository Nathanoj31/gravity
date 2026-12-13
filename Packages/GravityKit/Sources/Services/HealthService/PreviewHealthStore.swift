import Domain
import Foundation

/// Attrappe für Tests und Previews: speichert alles im Speicher.
public final class PreviewHealthStore: HealthStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedSamples: [HealthQuantitySample] = []
    private var storedWorkouts: [HealthWorkoutRecord] = []
    private var externalWorkouts: [HealthWorkoutSample] = []
    private var storedMetrics: WorkoutHealthMetrics

    public let isAvailable: Bool
    /// Lässt Schreibvorgänge scheitern, um die Warteschlange zu testen.
    public var failsWrites = false

    public init(
        isAvailable: Bool = true,
        samples: [HealthQuantitySample] = [],
        metrics: WorkoutHealthMetrics = WorkoutHealthMetrics(averageHeartRate: 118, maximumHeartRate: 164, activeEnergy: 312)
    ) {
        self.isAvailable = isAvailable
        self.storedSamples = samples
        self.storedMetrics = metrics
    }

    public var savedWorkouts: [HealthWorkoutRecord] {
        lock.withLock { storedWorkouts }
    }

    public var allSamples: [HealthQuantitySample] {
        lock.withLock { storedSamples }
    }

    public func requestAuthorization() async throws {
        guard isAvailable else { throw HealthServiceError.notAvailable }
    }

    public func save(_ kind: HealthQuantityKind, value: Double, date: Date, gravityID: UUID) async throws -> String {
        try checkWrite()
        let sample = HealthQuantitySample(healthID: UUID().uuidString, kind: kind, value: value, date: date, isFromGravity: true)
        lock.withLock { storedSamples.append(sample) }
        return sample.healthID
    }

    public func save(_ workout: HealthWorkoutRecord) async throws -> String {
        try checkWrite()
        lock.withLock { storedWorkouts.append(workout) }
        return UUID().uuidString
    }

    public func samples(of kind: HealthQuantityKind, since start: Date) async throws -> [HealthQuantitySample] {
        lock.withLock {
            storedSamples.filter { $0.kind == kind && $0.date >= start }.sorted { $0.date < $1.date }
        }
    }

    public func workouts(since start: Date) async throws -> [HealthWorkoutSample] {
        lock.withLock {
            externalWorkouts.filter { $0.start >= start }.sorted { $0.start < $1.start }
        }
    }

    /// Fügt ein Training hinzu, als käme es von der Apple Watch.
    public func addExternalWorkout(_ workout: HealthWorkoutSample) {
        lock.withLock { externalWorkouts.append(workout) }
    }

    public func metrics(from start: Date, to end: Date) async throws -> WorkoutHealthMetrics {
        lock.withLock { storedMetrics }
    }

    /// Tageswerte für VO₂max und Ruhepuls; in Tests frei setzbar.
    public var trends: [HealthTrendKind: [HealthReading]] = [:]
    /// Pulswerte für Pulszonen; in Tests frei setzbar.
    public var heartRates: [HealthReading] = []
    public var profile = FitnessProfile()

    public func dailyAverages(of kind: HealthTrendKind, since start: Date) async throws -> [HealthReading] {
        lock.withLock { (trends[kind] ?? []).filter { $0.date >= start } }
    }

    public func heartRateSamples(from start: Date, to end: Date) async throws -> [HealthReading] {
        lock.withLock { heartRates.filter { $0.date >= start && $0.date <= end } }
    }

    public func fitnessProfile() -> FitnessProfile {
        lock.withLock { profile }
    }

    /// Tagessummen für Protein und Kalorien; in Tests frei setzbar.
    public var nutrition: [HealthNutritionKind: [HealthReading]] = [:]
    /// Schlafabschnitte; in Tests frei setzbar.
    public var sleep: [DateInterval] = []

    public func dailySums(of kind: HealthNutritionKind, since start: Date) async throws -> [HealthReading] {
        lock.withLock { (nutrition[kind] ?? []).filter { $0.date >= Calendar.current.startOfDay(for: start) } }
    }

    public func sleepIntervals(since start: Date) async throws -> [DateInterval] {
        lock.withLock { sleep.filter { $0.start >= start } }
    }

    public func deleteGravityData() async throws -> Int {
        lock.withLock {
            let count = storedWorkouts.count + storedSamples.count { $0.isFromGravity }
            storedWorkouts.removeAll()
            storedSamples.removeAll { $0.isFromGravity }
            return count
        }
    }

    /// Fügt eine Probe hinzu, als käme sie aus einer anderen App (z. B. einer Waage).
    public func addExternalSample(_ sample: HealthQuantitySample) {
        lock.withLock { storedSamples.append(sample) }
    }

    private func checkWrite() throws {
        if failsWrites { throw HealthServiceError.workoutNotSaved }
    }
}

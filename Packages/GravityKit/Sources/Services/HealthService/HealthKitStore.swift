import Domain
import Foundation
import HealthKit

/// Fehler beim Zugriff auf Apple Health.
public enum HealthServiceError: LocalizedError, Equatable {
    case notAvailable
    case workoutNotSaved

    public var errorDescription: String? {
        switch self {
        case .notAvailable: "Apple Health ist auf diesem Gerät nicht verfügbar."
        case .workoutNotSaved: "Das Training konnte nicht in Apple Health gespeichert werden."
        }
    }
}

/// Echte Anbindung an HealthKit (DA-02, DA-03).
///
/// `HKHealthStore` ist laut Apple thread-sicher; daher `@unchecked Sendable`.
public final class HealthKitStore: HealthStoring, @unchecked Sendable {
    private let store = HKHealthStore()

    public init() {}

    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func requestAuthorization() async throws {
        guard isAvailable else { throw HealthServiceError.notAvailable }
        let quantities = HealthQuantityKind.allCases.map(Self.type(for:))
        let shared: [HKSampleType] = quantities.map { $0 as HKSampleType } + [HKObjectType.workoutType()]
        let extraRead: [HKSampleType] = [
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming),
            HKQuantityType(.vo2Max),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.dietaryProtein),
            HKQuantityType(.dietaryEnergyConsumed),
            HKCategoryType(.sleepAnalysis),
        ]
        let characteristics: [HKObjectType] = [
            HKCharacteristicType(.dateOfBirth),
            HKCharacteristicType(.biologicalSex),
        ]
        let share = Set(shared)
        let read = Set((shared + extraRead).map { $0 as HKObjectType } + characteristics)
        try await store.requestAuthorization(toShare: share, read: read)
    }

    public func save(_ kind: HealthQuantityKind, value: Double, date: Date, gravityID: UUID) async throws -> String {
        let sample = HKQuantitySample(
            type: Self.type(for: kind),
            quantity: HKQuantity(unit: Self.unit(for: kind), doubleValue: Self.healthValue(value, kind: kind)),
            start: date,
            end: date,
            metadata: [HKMetadataKeyExternalUUID: gravityID.uuidString]
        )
        try await store.save(sample)
        return sample.uuid.uuidString
    }

    public func save(_ workout: HealthWorkoutRecord) async throws -> String {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = workout.activity == .cardio ? .mixedCardio : .traditionalStrengthTraining
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: workout.start)
        var metadata: [String: Any] = [HKMetadataKeyExternalUUID: workout.gravityID.uuidString, HKMetadataKeyIndoorWorkout: true]
        if let title = workout.title, !title.isEmpty {
            metadata[HKMetadataKeyWorkoutBrandName] = title
        }
        try await builder.addMetadata(metadata)
        try await builder.endCollection(at: workout.end)
        guard let saved = try await builder.finishWorkout() else { throw HealthServiceError.workoutNotSaved }
        return saved.uuid.uuidString
    }

    public func samples(of kind: HealthQuantityKind, since start: Date) async throws -> [HealthQuantitySample] {
        let predicate = HKSamplePredicate.quantitySample(
            type: Self.type(for: kind),
            predicate: HKQuery.predicateForSamples(withStart: start, end: nil)
        )
        let descriptor = HKSampleQueryDescriptor(
            predicates: [predicate],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let ownBundle = Bundle.main.bundleIdentifier
        return try await descriptor.result(for: store).map { sample in
            HealthQuantitySample(
                healthID: sample.uuid.uuidString,
                kind: kind,
                value: Self.gravityValue(sample.quantity.doubleValue(for: Self.unit(for: kind)), kind: kind),
                date: sample.startDate,
                isFromGravity: sample.sourceRevision.source.bundleIdentifier == ownBundle
            )
        }
    }

    public func workouts(since start: Date) async throws -> [HealthWorkoutSample] {
        let predicate = HKSamplePredicate.workout(HKQuery.predicateForSamples(withStart: start, end: nil))
        let descriptor = HKSampleQueryDescriptor(predicates: [predicate], sortDescriptors: [SortDescriptor(\.startDate)])
        let ownBundle = Bundle.main.bundleIdentifier
        let distanceTypes: [HKQuantityType] = [
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming),
        ]
        return try await descriptor.result(for: store).map { workout in
            let activity = HealthActivityNames.describe(workout.workoutActivityType)
            let distance = distanceTypes.lazy
                .compactMap { workout.statistics(for: $0)?.sumQuantity()?.doubleValue(for: .meter()) }
                .first
            let energy = workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
            return HealthWorkoutSample(
                healthID: workout.uuid.uuidString,
                activityName: activity.name,
                isCardio: activity.isCardio,
                start: workout.startDate,
                end: workout.endDate,
                distanceMeters: distance,
                activeEnergy: energy,
                isFromGravity: workout.sourceRevision.source.bundleIdentifier == ownBundle
            )
        }
    }

    public func metrics(from start: Date, to end: Date) async throws -> WorkoutHealthMetrics {
        let interval = HKQuery.predicateForSamples(withStart: start, end: end)
        let heartRate = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: interval),
            options: [.discreteAverage, .discreteMax]
        )
        let energy = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.activeEnergyBurned), predicate: interval),
            options: .cumulativeSum
        )
        let beatsPerMinute = HKUnit.count().unitDivided(by: .minute())
        let heart = try await heartRate.result(for: store)
        let burned = try await energy.result(for: store)
        return WorkoutHealthMetrics(
            averageHeartRate: heart?.averageQuantity()?.doubleValue(for: beatsPerMinute),
            maximumHeartRate: heart?.maximumQuantity()?.doubleValue(for: beatsPerMinute),
            activeEnergy: burned?.sumQuantity()?.doubleValue(for: .kilocalorie())
        )
    }

    public func dailyAverages(of kind: HealthTrendKind, since start: Date) async throws -> [HealthReading] {
        let type = Self.type(for: kind)
        let unit = Self.unit(for: kind)
        let anchor = Calendar.current.startOfDay(for: start)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: anchor, end: nil)),
            options: .discreteAverage,
            anchorDate: anchor,
            intervalComponents: DateComponents(day: 1)
        )
        return try await descriptor.result(for: store).statistics().compactMap { statistics in
            statistics.averageQuantity().map { HealthReading(date: statistics.startDate, value: $0.doubleValue(for: unit)) }
        }
    }

    public func heartRateSamples(from start: Date, to end: Date) async throws -> [HealthReading] {
        let predicate = HKSamplePredicate.quantitySample(
            type: HKQuantityType(.heartRate),
            predicate: HKQuery.predicateForSamples(withStart: start, end: end)
        )
        let descriptor = HKSampleQueryDescriptor(predicates: [predicate], sortDescriptors: [SortDescriptor(\.startDate)])
        let beatsPerMinute = HKUnit.count().unitDivided(by: .minute())
        return try await descriptor.result(for: store).map {
            HealthReading(date: $0.startDate, value: $0.quantity.doubleValue(for: beatsPerMinute))
        }
    }

    public func fitnessProfile() -> FitnessProfile {
        let birthDate = (try? store.dateOfBirthComponents()).flatMap { Calendar(identifier: .gregorian).date(from: $0) }
        let sex: HealthSex? = switch (try? store.biologicalSex())?.biologicalSex {
        case .female: .female
        case .male: .male
        case .other: .other
        default: nil
        }
        return FitnessProfile(birthDate: birthDate, sex: sex)
    }

    public func dailySums(of kind: HealthNutritionKind, since start: Date) async throws -> [HealthReading] {
        let anchor = Calendar.current.startOfDay(for: start)
        let type: HKQuantityType
        let unit: HKUnit
        switch kind {
        case .protein:
            type = HKQuantityType(.dietaryProtein)
            unit = .gram()
        case .dietaryEnergy:
            type = HKQuantityType(.dietaryEnergyConsumed)
            unit = .kilocalorie()
        }
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: anchor, end: nil)),
            options: .cumulativeSum,
            anchorDate: anchor,
            intervalComponents: DateComponents(day: 1)
        )
        return try await descriptor.result(for: store).statistics().compactMap { statistics in
            statistics.sumQuantity().map { HealthReading(date: statistics.startDate, value: $0.doubleValue(for: unit)) }
        }
    }

    public func sleepIntervals(since start: Date) async throws -> [DateInterval] {
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let predicate = HKSamplePredicate.categorySample(
            type: HKCategoryType(.sleepAnalysis),
            predicate: HKQuery.predicateForSamples(withStart: start, end: nil)
        )
        let descriptor = HKSampleQueryDescriptor(predicates: [predicate], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await descriptor.result(for: store)
            .filter { asleep.contains($0.value) && $0.endDate > $0.startDate }
            .map { DateInterval(start: $0.startDate, end: $0.endDate) }
    }

    // MARK: - Typen und Einheiten

    private static func type(for kind: HealthTrendKind) -> HKQuantityType {
        switch kind {
        case .vo2Max: HKQuantityType(.vo2Max)
        case .restingHeartRate: HKQuantityType(.restingHeartRate)
        }
    }

    private static func unit(for kind: HealthTrendKind) -> HKUnit {
        switch kind {
        case .vo2Max: HKUnit(from: "ml/kg*min")
        case .restingHeartRate: HKUnit.count().unitDivided(by: .minute())
        }
    }

    private static func type(for kind: HealthQuantityKind) -> HKQuantityType {
        switch kind {
        case .bodyMass: HKQuantityType(.bodyMass)
        case .bodyFatPercentage: HKQuantityType(.bodyFatPercentage)
        case .waistCircumference: HKQuantityType(.waistCircumference)
        }
    }

    private static func unit(for kind: HealthQuantityKind) -> HKUnit {
        switch kind {
        case .bodyMass: .gramUnit(with: .kilo)
        case .bodyFatPercentage: .percent()
        case .waistCircumference: .meterUnit(with: .centi)
        }
    }

    /// Health speichert Körperfett als Anteil (0,18), Gravity als Prozent (18).
    private static func healthValue(_ value: Double, kind: HealthQuantityKind) -> Double {
        kind == .bodyFatPercentage ? value / 100 : value
    }

    private static func gravityValue(_ value: Double, kind: HealthQuantityKind) -> Double {
        kind == .bodyFatPercentage ? value * 100 : value
    }
}

/// Deutsche Namen der häufigsten Health-Aktivitäten.
enum HealthActivityNames {
    static func describe(_ type: HKWorkoutActivityType) -> (name: String, isCardio: Bool) {
        let cardio: [HKWorkoutActivityType: String] = [
            .running: "Laufen",
            .walking: "Gehen",
            .hiking: "Wandern",
            .cycling: "Radfahren",
            .swimming: "Schwimmen",
            .rowing: "Rudern",
            .elliptical: "Crosstrainer",
            .stairClimbing: "Treppensteigen",
            .stairs: "Treppensteigen",
            .jumpRope: "Seilspringen",
            .highIntensityIntervalTraining: "HIIT",
        ]
        let other: [HKWorkoutActivityType: String] = [
            .traditionalStrengthTraining: GymActivity.strengthTraining,
            .functionalStrengthTraining: GymActivity.strengthTraining,
            .coreTraining: GymActivity.coreTraining,
            .yoga: "Yoga",
            .flexibility: "Dehnen",
            .cooldown: "Dehnen",
        ]
        if let name = cardio[type] { return (name, true) }
        return (other[type] ?? "Training", false)
    }
}

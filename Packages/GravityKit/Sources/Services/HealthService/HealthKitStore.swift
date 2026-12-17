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
        // Puls und Energie: als Kopie am Gravity-Training (F1).
        let shared: [HKSampleType] = quantities.map { $0 as HKSampleType }
            + [HKObjectType.workoutType(), HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
        let extraRead: [HKSampleType] = [
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming),
            HKQuantityType(.vo2Max),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.heartRateVariabilitySDNN),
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
        let samples = Self.measuredSamples(of: workout).filter {
            // Ohne Schreibrecht für Puls/Energie das Training trotzdem speichern, nur ohne Kopien.
            store.authorizationStatus(for: $0.sampleType) == .sharingAuthorized
        }
        if !samples.isEmpty {
            try await builder.addSamples(samples)
        }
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
                isFromGravity: Self.isGravity(sample.sourceRevision.source, ownBundle: ownBundle)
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
                isFromGravity: Self.isGravity(workout.sourceRevision.source, ownBundle: ownBundle)
            )
        }
    }

    public func deleteGravityData() async throws -> Int {
        guard isAvailable else { throw HealthServiceError.notAvailable }
        let ownData = HKQuery.predicateForObjects(from: HKSource.default())
        // Trainings zuerst: Health löscht die daran hängenden Puls- und Energie-Kopien dann gleich mit.
        let quantities: [HKObjectType] = HealthQuantityKind.allCases.map { kind -> HKObjectType in Self.type(for: kind) }
        let types: [HKObjectType] = [HKObjectType.workoutType()] + quantities
            + [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
        var deleted = 0
        for type in types {
            deleted += try await deleteObjects(of: type, matching: ownData)
        }
        return deleted
    }

    private func deleteObjects(of type: HKObjectType, matching predicate: NSPredicate) async throws -> Int {
        try await withCheckedThrowingContinuation { continuation in
            store.deleteObjects(of: type, predicate: predicate) { _, count, error in
                if let error {
                    // Nichts zu löschen ist kein Fehler.
                    if (error as? HKError)?.code == .errorNoData {
                        continuation.resume(returning: 0)
                    } else {
                        continuation.resume(throwing: error)
                    }
                } else {
                    continuation.resume(returning: count)
                }
            }
        }
    }

    /// Energie und Puls, die die Apple Watch während des Trainings gemessen hat, als Kopie am Gravity-Training (F1).
    ///
    /// So zeigen Health und Fitness Kalorien und Puls am Training. Die Tagessumme der aktiven Energie
    /// verdoppelt sich nicht: Health fasst sich überlappende Werte mehrerer Quellen nach der Quellen-Reihenfolge
    /// zusammen, und die Apple Watch steht dort vor Gravity.
    private static func measuredSamples(of workout: HealthWorkoutRecord) -> [HKSample] {
        var samples: [HKSample] = []
        if let energy = workout.activeEnergy, energy > 0 {
            samples.append(HKQuantitySample(
                type: HKQuantityType(.activeEnergyBurned),
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: energy),
                start: workout.start,
                end: workout.end
            ))
        }
        let beatsPerMinute = HKUnit.count().unitDivided(by: .minute())
        for reading in workout.heartRates where (workout.start...workout.end).contains(reading.date) {
            samples.append(HKQuantitySample(
                type: HKQuantityType(.heartRate),
                quantity: HKQuantity(unit: beatsPerMinute, doubleValue: reading.value),
                start: reading.date,
                end: reading.date
            ))
        }
        return samples
    }

    /// iPhone-App oder Gravity auf der Watch (`….watchkitapp`): beides ist Gravity selbst.
    private static func isGravity(_ source: HKSource, ownBundle: String?) -> Bool {
        guard let ownBundle else { return false }
        return source.bundleIdentifier == ownBundle || source.bundleIdentifier.hasPrefix(ownBundle + ".")
    }

    /// Zeitraum ohne die Werte, die Gravity selbst geschrieben hat (sonst zählten die Kopien aus F1 doppelt).
    private static func othersSamples(from start: Date, to end: Date) -> NSPredicate {
        NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end),
            NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: HKSource.default())),
        ])
    }

    public func metrics(from start: Date, to end: Date) async throws -> WorkoutHealthMetrics {
        let interval = Self.othersSamples(from: start, to: end)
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
            predicate: Self.othersSamples(from: start, to: end)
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

    public func observeSleep(_ onChange: @escaping @Sendable () async -> Void) {
        let type = HKCategoryType(.sleepAnalysis)
        let query = HKObserverQuery(sampleType: type, predicate: nil) { _, completion, error in
            let done = ObserverCompletion(call: completion)
            guard error == nil else {
                done.call()
                return
            }
            Task {
                await onChange()
                done.call()
            }
        }
        store.execute(query)
        // Weckt die App, sobald die Uhr die Nacht ans iPhone gibt (Entitlement „Background Delivery“).
        store.enableBackgroundDelivery(for: type, frequency: .immediate) { _, _ in }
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
        case .heartRateVariability: HKQuantityType(.heartRateVariabilitySDNN)
        }
    }

    private static func unit(for kind: HealthTrendKind) -> HKUnit {
        switch kind {
        case .vo2Max: HKUnit(from: "ml/kg*min")
        case .restingHeartRate: HKUnit.count().unitDivided(by: .minute())
        case .heartRateVariability: HKUnit.secondUnit(with: .milli)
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

/// Der Abschluss-Handler einer Observer-Query ist laut Apple aus jedem Thread aufrufbar.
private struct ObserverCompletion: @unchecked Sendable {
    let call: () -> Void
}

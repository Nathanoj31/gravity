import Domain
import Foundation
@testable import HealthService
import Persistence
import SwiftData
import Testing

@MainActor
struct HealthSyncManagerTests {
    private let container: ModelContainer
    private let store = PreviewHealthStore()
    private let defaults: UserDefaults
    private let start = Date(timeIntervalSince1970: 1_000_000)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        let suite = "HealthSyncManagerTests.\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: suite))
    }

    private func makeManager(now: Date? = nil) -> HealthSyncManager {
        let date = now ?? start
        let manager = HealthSyncManager(context: container.mainContext, store: store, defaults: defaults) { date }
        // Die Tests prüfen das Warten auf Watch-Daten gesondert.
        manager.settleDelay = nil
        return manager
    }

    private func finishedWorkout(at date: Date, kind: ExerciseKind = .weightReps) throws -> Workout {
        let context = container.mainContext
        let workout = Workout(startedAt: date)
        workout.endedAt = date.addingTimeInterval(3_600)
        context.insert(workout)
        let exercise = Exercise(name: "Übung", kind: kind, equipment: .barbell)
        context.insert(exercise)
        let entry = WorkoutExercise(order: 0)
        context.insert(entry)
        entry.exercise = exercise
        workout.exercises = [entry]
        try context.save()
        return workout
    }

    @Test func importsHistoryOnceWithoutDuplicates() async throws {
        let manager = makeManager()
        store.addExternalWorkout(HealthWorkoutSample(
            healthID: "run-1",
            activityName: "Laufen",
            isCardio: true,
            start: start.addingTimeInterval(3_600),
            end: start.addingTimeInterval(5_400),
            distanceMeters: 5_000
        ))
        store.addExternalWorkout(HealthWorkoutSample(
            healthID: "lift-1",
            activityName: "Krafttraining",
            isCardio: false,
            start: start.addingTimeInterval(90_000),
            end: start.addingTimeInterval(93_600)
        ))
        store.addExternalWorkout(HealthWorkoutSample(
            healthID: "own",
            activityName: "Krafttraining",
            isCardio: false,
            start: start.addingTimeInterval(200_000),
            end: start.addingTimeInterval(203_600),
            isFromGravity: true
        ))
        store.addExternalSample(HealthQuantitySample(healthID: "w-1", kind: .bodyMass, value: 81.2, date: start.addingTimeInterval(100)))

        let first = try await manager.importHistory(since: start)
        #expect(first == HealthImportResult(workouts: 2, bodyWeights: 1, skipped: 0))
        let second = try await manager.importHistory(since: start)
        #expect(second == HealthImportResult(workouts: 0, bodyWeights: 0, skipped: 3))

        let workouts = try container.mainContext.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        #expect(workouts.count == 2)
        let run = try #require(workouts.first)
        #expect(run.source == .imported)
        #expect(run.title == "Laufen")
        let set = try #require(run.orderedExercises.first?.sets?.first)
        #expect(set.distanceMeters == 5_000)
        #expect(set.durationSeconds == 1_800)
        #expect(run.orderedExercises.first?.exercise?.kind == .cardio)
    }

    @Test func importSkipsWorkoutsRecordedAlongsideGravity() async throws {
        let manager = makeManager()
        // Gravity-Training mit Kraftübung von start+1h bis start+2h.
        _ = try finishedWorkout(at: start.addingTimeInterval(3_600))
        // Früher schon übernommener Watch-Doppelgänger ohne Übungen.
        let old = Workout(startedAt: start.addingTimeInterval(3_500), source: .imported)
        old.endedAt = start.addingTimeInterval(7_000)
        old.healthKitID = "old-watch"
        container.mainContext.insert(old)
        try container.mainContext.save()

        store.addExternalWorkout(HealthWorkoutSample(
            healthID: "watch-lift",
            activityName: "Krafttraining",
            isCardio: false,
            start: start.addingTimeInterval(3_660),
            end: start.addingTimeInterval(7_100)
        ))
        // Laufband auf der Watch zur selben Zeit: Gravity hat kein Cardio geloggt, also behalten.
        store.addExternalWorkout(HealthWorkoutSample(
            healthID: "watch-treadmill",
            activityName: "Laufen",
            isCardio: true,
            start: start.addingTimeInterval(6_000),
            end: start.addingTimeInterval(6_900)
        ))
        // Später, ohne Überschneidung: normal übernehmen.
        store.addExternalWorkout(HealthWorkoutSample(
            healthID: "later",
            activityName: "Krafttraining",
            isCardio: false,
            start: start.addingTimeInterval(90_000),
            end: start.addingTimeInterval(93_600)
        ))

        let result = try await manager.importHistory(since: start)

        #expect(result.workouts == 2)
        #expect(result.duplicates == 2)
        let imported = try container.mainContext.fetch(FetchDescriptor<Workout>())
            .filter { $0.source == .imported }
            .compactMap(\.healthKitID)
            .sorted()
        #expect(imported == ["later", "watch-treadmill"])
    }

    @Test func workoutCarriesWatchEnergyAndHeartRate() async throws {
        let manager = makeManager()
        await manager.enable()
        let workout = try finishedWorkout(at: start.addingTimeInterval(60))
        store.heartRates = [
            HealthReading(date: start.addingTimeInterval(600), value: 120),
            HealthReading(date: start.addingTimeInterval(1_200), value: 140),
        ]

        await manager.sync()

        let saved = try #require(store.savedWorkouts.first)
        #expect(saved.gravityID == workout.id)
        #expect(saved.activeEnergy == 312)
        #expect(saved.heartRates.count == 2)
    }

    @Test func workoutWaitsForWatchDataBeforeWriting() async throws {
        let clock = SyncClock(date: start)
        let manager = HealthSyncManager(context: container.mainContext, store: store, defaults: defaults) { clock.date }
        await manager.enable()
        let workout = try finishedWorkout(at: start.addingTimeInterval(60))
        let end = try #require(workout.endedAt)

        clock.date = end.addingTimeInterval(120)
        await manager.sync()
        #expect(store.savedWorkouts.isEmpty)
        #expect(manager.pendingCount() == 1)

        clock.date = end.addingTimeInterval(11 * 60)
        await manager.sync()
        #expect(store.savedWorkouts.count == 1)
    }

    @Test func doesNothingUntilEnabled() async throws {
        let manager = makeManager()
        _ = try finishedWorkout(at: start.addingTimeInterval(60))
        await manager.sync()
        #expect(store.savedWorkouts.isEmpty)
        #expect(!manager.isEnabled)
    }

    @Test func writesWorkoutsAndMeasurementsAfterEnabling() async throws {
        let manager = makeManager()
        await manager.enable()
        let workout = try finishedWorkout(at: start.addingTimeInterval(60))
        let body = SwiftDataBodyMeasurementRepository(context: container.mainContext)
        let weight = try body.add(.bodyWeight, value: 82, at: start.addingTimeInterval(120))
        let arm = try body.add(.armLeft, value: 38, at: start.addingTimeInterval(120))

        await manager.sync()

        let savedIDs = store.savedWorkouts.map { $0.gravityID }
        #expect(savedIDs == [workout.id])
        #expect(store.savedWorkouts.first?.activity == .strength)
        #expect(workout.healthKitID != nil)
        #expect(weight.healthKitID != nil)
        // Armumfang gibt es in Apple Health nicht.
        #expect(arm.healthKitID == nil)
        #expect(manager.pendingCount() == 0)

        await manager.sync()
        #expect(store.savedWorkouts.count == 1)
    }

    @Test func skipsWorkoutsFromBeforeEnabling() async throws {
        _ = try finishedWorkout(at: start.addingTimeInterval(-86_400))
        let manager = makeManager()
        await manager.enable()
        #expect(store.savedWorkouts.isEmpty)
    }

    @Test func failedWritesStayPendingAndAreRetried() async throws {
        let manager = makeManager()
        await manager.enable()
        store.failsWrites = true
        let workout = try finishedWorkout(at: start.addingTimeInterval(60))

        await manager.sync()
        #expect(workout.healthKitID == nil)
        #expect(manager.lastError != nil)
        #expect(manager.pendingCount() == 1)

        store.failsWrites = false
        await manager.sync()
        #expect(workout.healthKitID != nil)
        #expect(manager.lastError == nil)
    }

    @Test func cardioOnlyWorkoutIsWrittenAsCardio() async throws {
        let manager = makeManager()
        await manager.enable()
        _ = try finishedWorkout(at: start.addingTimeInterval(60), kind: .cardio)
        await manager.sync()
        #expect(store.savedWorkouts.first?.activity == .cardio)
    }

    @Test func importsBodyWeightFromOtherAppsOnce() async throws {
        store.addExternalSample(HealthQuantitySample(healthID: "scale-1", kind: .bodyMass, value: 81.2, date: start.addingTimeInterval(-3_600)))
        store.addExternalSample(HealthQuantitySample(
            healthID: "own-1",
            kind: .bodyMass,
            value: 90,
            date: start.addingTimeInterval(-1_800),
            isFromGravity: true
        ))
        let manager = makeManager()
        await manager.enable()
        await manager.sync()

        let body = SwiftDataBodyMeasurementRepository(context: container.mainContext)
        let weights = try body.measurements(of: .bodyWeight)
        let values = weights.map { $0.value }
        #expect(values == [81.2])
        #expect(weights.first?.healthKitID == "scale-1")
        // Übernommene Werte werden nicht zurückgeschrieben.
        #expect(store.allSamples.count == 2)
    }

    /// Zwei Apps schreiben denselben Wiegewert in Health: Er zählt nur einmal; alte Doppel werden gelöscht.
    @Test func importsSameWeightFromTwoAppsOnce() async throws {
        let date = start.addingTimeInterval(-3_600)
        let body = SwiftDataBodyMeasurementRepository(context: container.mainContext)
        // Doppel aus einer früheren Version.
        try body.add(.bodyWeight, value: 63.2, at: date, customName: nil, healthKitID: "old-a")
        try body.add(.bodyWeight, value: 63.2, at: date, customName: nil, healthKitID: "old-b")
        store.addExternalSample(HealthQuantitySample(healthID: "scale-1", kind: .bodyMass, value: 63.2, date: date))
        store.addExternalSample(HealthQuantitySample(healthID: "app-2", kind: .bodyMass, value: 63.2, date: date.addingTimeInterval(5)))
        store.addExternalSample(HealthQuantitySample(healthID: "scale-2", kind: .bodyMass, value: 63.4, date: date.addingTimeInterval(5)))
        let manager = makeManager()
        await manager.enable()
        await manager.sync()

        let values = try body.measurements(of: .bodyWeight).map(\.value)
        #expect(values == [63.2, 63.4])
    }

    @Test func resetDeletesOwnHealthDataAndImportsScaleWeightsAgain() async throws {
        store.addExternalSample(HealthQuantitySample(healthID: "scale-1", kind: .bodyMass, value: 81.2, date: start.addingTimeInterval(-3_600)))
        let manager = makeManager()
        await manager.enable()
        _ = try finishedWorkout(at: start.addingTimeInterval(60))
        let body = SwiftDataBodyMeasurementRepository(context: container.mainContext)
        _ = try body.add(.bodyWeight, value: 82, at: start.addingTimeInterval(120))
        await manager.sync()
        #expect(store.savedWorkouts.count == 1)

        // Wie „Testdaten löschen“: Gravity leert seine Datenbank, danach räumt Health auf.
        let context = container.mainContext
        for workout in try context.fetch(FetchDescriptor<Workout>()) {
            context.delete(workout)
        }
        for measurement in try context.fetch(FetchDescriptor<BodyMeasurement>()) {
            context.delete(measurement)
        }
        try context.save()

        let deleted = try await manager.resetAfterDataReset(deletingGravityData: true)
        #expect(deleted == 2)
        #expect(store.savedWorkouts.isEmpty)
        let healthIDs = store.allSamples.map { $0.healthID }
        #expect(healthIDs == ["scale-1"])
        let weights = try body.measurements(of: .bodyWeight).map { $0.healthKitID }
        #expect(weights == ["scale-1"])
    }

    @Test func metricsNeedEnabledSync() async throws {
        let workout = try finishedWorkout(at: start)
        let manager = makeManager()
        #expect(await manager.metrics(for: workout) == nil)
        await manager.enable()
        #expect(await manager.metrics(for: workout)?.averageHeartRate == 118)
    }

    @Test func fitnessDataCollectsTrendsAndWorkoutValues() async throws {
        let workout = try finishedWorkout(at: start.addingTimeInterval(-86_400))
        store.trends[.vo2Max] = [HealthReading(date: start.addingTimeInterval(-2 * 86_400), value: 46.2)]
        store.heartRates = [
            HealthReading(date: workout.startedAt.addingTimeInterval(60), value: 120),
            HealthReading(date: start.addingTimeInterval(-100 * 86_400), value: 60),
        ]
        let manager = makeManager()
        #expect(await manager.fitnessData(for: [workout]) == nil)
        await manager.enable()

        let data = try #require(await manager.fitnessData(for: [workout]))
        #expect(data.vo2Max.map(\.value) == [46.2])
        #expect(data.workoutEnergy[workout.id] == 312)
        #expect(data.workoutHeartRates[workout.id]?.map(\.value) == [120])
    }

    @Test func fitnessDataReadsNutritionAndSleep() async throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: start)
        store.nutrition[.protein] = [HealthReading(date: today, value: 82)]
        store.nutrition[.dietaryEnergy] = [HealthReading(date: today, value: 2_140)]
        // 23:00 bis 6:30 am Morgen von `start`.
        let bedtime = today.addingTimeInterval(-3_600)
        store.sleep = [DateInterval(start: bedtime, duration: 7.5 * 3_600)]
        let manager = makeManager()
        #expect(await manager.proteinToday() == nil)
        await manager.enable()

        let data = try #require(await manager.fitnessData(for: []))
        #expect(data.protein.map(\.value) == [82])
        #expect(data.dietaryEnergy.map(\.value) == [2_140])
        #expect(data.sleep.count == 1)
        #expect(data.sleep.first?.asleep == 7.5 * 3_600)
        #expect(await manager.proteinToday() == 82)
    }
}

private final class SyncClock: @unchecked Sendable {
    var date: Date

    init(date: Date) {
        self.date = date
    }
}

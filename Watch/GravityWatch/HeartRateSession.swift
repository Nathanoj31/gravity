import Foundation
import HealthKit

/// Hält während des Trainings eine Workout-Session auf der Watch offen: Der Pulssensor misst laufend,
/// und die App bleibt im Vordergrund. Das Training selbst speichert das iPhone in Apple Health;
/// die Session hier wird darum am Ende verworfen, damit kein doppeltes Workout entsteht.
@MainActor
final class HeartRateSession: NSObject {
    var onReading: (@MainActor (Int, Date) -> Void)?
    /// Aktive kcal seit Beginn der Session (Ideenliste 15.12., 9C).
    var onEnergy: (@MainActor (Double) -> Void)?

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    func start() {
        guard HKHealthStore.isHealthDataAvailable(), session == nil else { return }
        store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]) { granted, _ in
            // Ohne Freigabe läuft die Watch-App ohne Puls weiter.
            guard granted else { return }
            Task { @MainActor in
                self.begin()
            }
        }
    }

    func stop() {
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
    }

    private func begin() {
        guard session == nil else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        guard let session = try? HKWorkoutSession(healthStore: store, configuration: configuration) else { return }
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        builder.delegate = self
        self.session = session
        self.builder = builder
        let start = Date.now
        session.startActivity(with: start)
        builder.beginCollection(withStart: start) { _, _ in }
    }
}

extension HeartRateSession: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let energyType = HKQuantityType(.activeEnergyBurned)
        if collectedTypes.contains(energyType), let sum = workoutBuilder.statistics(for: energyType)?.sumQuantity() {
            let kilocalories = sum.doubleValue(for: .kilocalorie())
            Task { @MainActor in
                self.onEnergy?(kilocalories)
            }
        }
        let type = HKQuantityType(.heartRate)
        guard collectedTypes.contains(type),
              let statistics = workoutBuilder.statistics(for: type),
              let quantity = statistics.mostRecentQuantity()
        else { return }
        let beatsPerMinute = Int(quantity.doubleValue(for: .count().unitDivided(by: .minute())).rounded())
        let date = statistics.mostRecentQuantityDateInterval()?.end ?? .now
        Task { @MainActor in
            self.onReading?(beatsPerMinute, date)
        }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

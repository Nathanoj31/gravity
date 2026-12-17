import Foundation
import HealthKit
import Observation

/// Ein Herzfrequenz-Messwert aus Apple Health.
public struct HeartRateReading: Equatable, Sendable {
    public var beatsPerMinute: Int
    public var date: Date

    public init(beatsPerMinute: Int, date: Date) {
        self.beatsPerMinute = beatsPerMinute
        self.date = date
    }

    /// Ältere Werte zeigen wir nicht mehr als „aktuell“ an.
    public static let maximumAge: TimeInterval = 10 * 60

    public func isFresh(at now: Date = .now) -> Bool {
        now.timeIntervalSince(date) <= Self.maximumAge
    }
}

/// Liefert die aktuelle Herzfrequenz während eines Trainings (Live-Workout und Live Activity).
///
/// Die Werte kommen von der Apple Watch über Apple Health. Läuft auf der Watch ein Training,
/// kommen sie alle paar Sekunden, sonst nur alle paar Minuten. Ohne Watch bleibt `latest` leer.
@MainActor
public protocol HeartRateMonitoring: AnyObject {
    var latest: HeartRateReading? { get }
    func start(since start: Date)
    func stop()
    /// Puls aus einer anderen Quelle, z. B. live von der Gravity-App auf der Watch.
    func receive(_ reading: HeartRateReading)
    /// Aktive kcal seit Trainingsbeginn, live von der Watch; `nil` ohne Watch. Bleibt nach `stop()` stehen,
    /// damit die Zusammenfassung sie zeigen kann, und wird beim nächsten `start` geleert.
    var activeEnergy: Double? { get }
    func receiveEnergy(_ kilocalories: Double)
}

/// Echte Implementierung über eine fortlaufende HealthKit-Abfrage.
@MainActor
@Observable
public final class HealthKitHeartRateMonitor: HeartRateMonitoring {
    public private(set) var latest: HeartRateReading?
    public private(set) var activeEnergy: Double?

    private let source = HeartRateSource()
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var startedAt: Date?

    public init() {}

    public func start(since start: Date) {
        guard HKHealthStore.isHealthDataAvailable(), startedAt != start else { return }
        stop()
        activeEnergy = nil
        startedAt = start
        let readings = source.readings(since: start)
        task = Task { [weak self] in
            do {
                for try await reading in readings {
                    self?.receive(reading)
                }
            } catch {
                // Keine Freigabe oder Abfrage beendet: Training läuft ohne Puls weiter.
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
        startedAt = nil
        latest = nil
    }

    public func receive(_ reading: HeartRateReading) {
        guard reading.date >= (latest?.date ?? .distantPast) else { return }
        latest = reading
    }

    public func receiveEnergy(_ kilocalories: Double) {
        guard kilocalories >= 0 else { return }
        activeEnergy = kilocalories
    }
}

/// Fortlaufende HealthKit-Abfrage außerhalb des Main Actors. `HKHealthStore` ist laut Apple thread-sicher.
private final class HeartRateSource: @unchecked Sendable {
    private let store = HKHealthStore()

    func readings(since start: Date) -> AsyncThrowingStream<HeartRateReading, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task.detached { [self] in
                // Etwas früher anfangen, damit direkt nach dem Start schon ein Wert da ist.
                let predicate = HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-5 * 60), end: nil)
                let descriptor = HKAnchoredObjectQueryDescriptor(
                    predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: predicate)],
                    anchor: nil
                )
                let unit = HKUnit.count().unitDivided(by: .minute())
                do {
                    for try await update in descriptor.results(for: self.store) {
                        guard let newest = update.addedSamples.max(by: { $0.endDate < $1.endDate }) else { continue }
                        continuation.yield(HeartRateReading(
                            beatsPerMinute: Int(newest.quantity.doubleValue(for: unit).rounded()),
                            date: newest.endDate
                        ))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Attrappe für Previews und Tests.
@MainActor
@Observable
public final class PreviewHeartRateMonitor: HeartRateMonitoring {
    public var latest: HeartRateReading?
    public var activeEnergy: Double?

    public init(beatsPerMinute: Int? = 118) {
        latest = beatsPerMinute.map { HeartRateReading(beatsPerMinute: $0, date: .now) }
    }

    public func start(since start: Date) {}
    public func stop() {}
    public func receive(_ reading: HeartRateReading) {
        latest = reading
    }

    public func receiveEnergy(_ kilocalories: Double) {
        activeEnergy = kilocalories
    }
}

import CoreLocation
import Foundation
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

/// Prüft bei jeder Ankunft am Gym erst die echte Position, bevor „Im Gym?“ erscheint.
///
/// Hintergrund (17.12.2026): Die reine Region-Mitteilung (`UNLocationNotificationTrigger`) kam an der Uni in
/// Karlsruhe statt im Gym in Ettlingen. iOS überwacht Regionen stromsparend über WLAN und Mobilfunk; in großen
/// Gebäuden springt diese grobe Position manchmal kilometerweit und löst die Region fälschlich aus.
/// Darum weckt die Region hier nur Gravity (`CLMonitor`, braucht Standortzugriff „Immer“). Gravity misst dann
/// genau nach und meldet sich nur, wenn man wirklich am Gym ist.
@MainActor
public final class GymArrivalMonitor {
    public static let shared = GymArrivalMonitor()

    private static let monitorName = "gravity.gym"
    private static let conditionID = "gym"
    private static let lastNotifiedKey = "gym.checkInLastNotified"
    /// Höchstens eine Mitteilung in diesem Abstand, auch wenn man kurz rausgeht (z. B. zum Auto).
    nonisolated static let cooldown: TimeInterval = 4 * 3_600

    private let defaults: UserDefaults
    private var monitor: CLMonitor?
    /// Läuft gerade ein Öffnen? Zwei Monitore mit demselben Namen erlaubt iOS nicht.
    private var opening: Task<CLMonitor, Never>?
    private var eventsTask: Task<Void, Never>?
    private var gym: GymLocation?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Überwacht den Gym-Standort (ersetzt einen früheren). Muss bei jedem App-Start laufen
    /// (`LocationCheckInReminder.resumeAtLaunch()`): iOS weckt Gravity für Ereignisse und erwartet,
    /// dass der Monitor gleich wieder lauscht.
    public func start(at gym: GymLocation) async {
        self.gym = gym
        let monitor = await openMonitor()
        // Gleiche Region nicht neu anlegen: Beim Wecken durch iOS wartet sonst ein Ereignis, das verloren ginge.
        if let existing = await monitor.record(for: Self.conditionID)?.condition as? CLMonitor.CircularGeographicCondition,
           existing.center.latitude == gym.latitude,
           existing.center.longitude == gym.longitude,
           existing.radius == gym.radius {
            return
        }
        let condition = CLMonitor.CircularGeographicCondition(
            center: CLLocationCoordinate2D(latitude: gym.latitude, longitude: gym.longitude),
            radius: gym.radius
        )
        await monitor.remove(Self.conditionID)
        await monitor.add(condition, identifier: Self.conditionID, assuming: .unsatisfied)
    }

    public func stop() async {
        gym = nil
        guard let monitor else { return }
        await monitor.remove(Self.conditionID)
    }

    private func openMonitor() async -> CLMonitor {
        if let monitor { return monitor }
        if let opening { return await opening.value }
        let opening = Task { await makeMonitor() }
        self.opening = opening
        return await opening.value
    }

    private func makeMonitor() async -> CLMonitor {
        let monitor = await CLMonitor(Self.monitorName)
        self.monitor = monitor
        eventsTask = Task { [weak self] in
            do {
                for try await event in await monitor.events where event.identifier == Self.conditionID {
                    guard event.state == .satisfied else { continue }
                    await self?.handleArrival()
                }
            } catch {
                // Der Monitor endet nur, wenn iOS ihn schließt; beim nächsten Start lauscht er wieder.
            }
        }
        return monitor
    }

    private func handleArrival() async {
        guard let gym, Self.shouldNotify(lastNotified: defaults.object(forKey: Self.lastNotifiedKey) as? Date, now: .now) else {
            return
        }
        #if canImport(UIKit)
        // Nach dem Wecken lässt iOS Gravity nur Sekunden laufen; so bleibt Zeit für eine genaue Messung.
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "gravity.gym-arrival")
        defer { UIApplication.shared.endBackgroundTask(backgroundTask) }
        #endif
        guard let position = await PreciseLocationRequest().run() else { return }
        guard Self.isAtGym(position, gym: gym) else { return }
        defaults.set(Date.now, forKey: Self.lastNotifiedKey)
        let request = UNNotificationRequest(
            identifier: CheckInNotification.identifier,
            content: LocationCheckInReminder.content,
            trigger: nil
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Regeln (testbar)

    /// Gilt eine Messung als „am Gym“? Die Position muss genau genug sein und samt Messungenauigkeit
    /// im Gym-Radius liegen. Lieber eine Erinnerung verpassen als eine falsche schicken.
    nonisolated static func isAtGym(_ location: CLLocation, gym: GymLocation) -> Bool {
        let accuracy = location.horizontalAccuracy
        guard accuracy >= 0, accuracy <= maximumAccuracy else { return false }
        let center = CLLocation(latitude: gym.latitude, longitude: gym.longitude)
        return location.distance(from: center) <= gym.radius + min(accuracy, gym.radius)
    }

    /// Ungenauere Messungen (nur Mobilfunk) werden verworfen.
    nonisolated static let maximumAccuracy: CLLocationAccuracy = 150

    nonisolated static func shouldNotify(lastNotified: Date?, now: Date) -> Bool {
        guard let lastNotified else { return true }
        return now.timeIntervalSince(lastNotified) >= cooldown
    }
}

/// Eine genaue Position, auch wenn Gravity im Hintergrund geweckt wurde (braucht „Immer“).
@MainActor
private final class PreciseLocationRequest: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?
    private var best: CLLocation?
    private var timeout: Task<Void, Never>?

    func run() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyBest
            manager.startUpdatingLocation()
            // iOS lässt Gravity nach dem Wecken nur kurz laufen: nach 20 s mit der besten Messung aufhören.
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(20))
                self?.finish()
            }
        }
    }

    private func finish() {
        manager.stopUpdatingLocation()
        timeout?.cancel()
        continuation?.resume(returning: best)
        continuation = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            for location in locations where location.horizontalAccuracy >= 0 {
                if best.map({ location.horizontalAccuracy < $0.horizontalAccuracy }) ?? true { best = location }
            }
            if let best, best.horizontalAccuracy <= 30 { finish() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        // `locationUnknown` heißt nur „noch keine Messung“; weiter warten.
        guard (error as? CLError)?.code != .locationUnknown else { return }
        Task { @MainActor in finish() }
    }
}

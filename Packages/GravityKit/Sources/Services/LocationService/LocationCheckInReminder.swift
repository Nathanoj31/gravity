import CoreLocation
import Foundation
import MapKit
import UserNotifications

/// Check-in-Erinnerung, sobald man beim Gym ankommt.
///
/// Mit Standortzugriff „Immer“ weckt die Region Gravity, und Gravity prüft die genaue Position, bevor es sich meldet
/// (`GymArrivalMonitor`). Nur mit „Beim Verwenden der App“ bleibt die reine Region-Mitteilung
/// (`UNLocationNotificationTrigger`); die kann iOS bei grober Position auch weit weg vom Gym auslösen.
@MainActor
public final class LocationCheckInReminder: CheckInReminding {
    private static let locationKey = "gym.location"
    private static let enabledKey = "gym.checkInEnabled"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var location: GymLocation? {
        defaults.data(forKey: Self.locationKey).flatMap { try? JSONDecoder().decode(GymLocation.self, from: $0) }
    }

    public var isEnabled: Bool {
        defaults.bool(forKey: Self.enabledKey)
    }

    public var checksExactPosition: Bool {
        get async { await LocationAuthorization.isAlways() }
    }

    public func currentLocation() async throws -> GymLocation {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        var best: CLLocation?
        var updates = 0
        for try await update in CLLocationUpdate.liveUpdates() {
            if update.authorizationDenied || update.authorizationDeniedGlobally {
                throw CheckInError.locationDenied
            }
            updates += 1
            if let location = update.location, location.horizontalAccuracy >= 0 {
                if best.map({ location.horizontalAccuracy < $0.horizontalAccuracy }) ?? true { best = location }
                if location.horizontalAccuracy <= 50 { break }
            }
            if updates >= 15 { break }
        }
        guard let best else { throw CheckInError.locationUnavailable }
        return GymLocation(latitude: best.coordinate.latitude, longitude: best.coordinate.longitude)
    }

    public func locations(forAddress address: String) async throws -> [GymLocation] {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let request = MKGeocodingRequest(addressString: trimmed) else {
            throw CheckInError.addressNotFound
        }
        let items = (try? await request.mapItems) ?? []
        let results = items.prefix(5).map { item in
            GymLocation(
                latitude: item.location.coordinate.latitude,
                longitude: item.location.coordinate.longitude,
                // Volle Adresse mit Ort, damit ein Treffer in der falschen Stadt auffällt.
                address: (item.address?.fullAddress ?? item.address?.shortAddress)
                    .map { $0.replacingOccurrences(of: "\n", with: ", ") } ?? item.name ?? trimmed
            )
        }
        guard !results.isEmpty else { throw CheckInError.addressNotFound }
        return Array(results)
    }

    public func save(_ location: GymLocation) {
        if let data = try? JSONEncoder().encode(location) {
            defaults.set(data, forKey: Self.locationKey)
        }
    }

    public func enable(at location: GymLocation) async throws {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { throw CheckInError.notificationsDenied }
        if await LocationAuthorization.status() == .notDetermined {
            _ = try await currentLocation()
        }

        save(location)
        defaults.set(true, forKey: Self.enabledKey)
        Self.registerCategory()
        // Fragt nach „Immer“; die Antwort stellt `AuthorizationWatcher` über `refresh()` um.
        await AuthorizationWatcher.shared.requestAlways { [weak self] in
            Task { await self?.refresh() }
        }
        await refresh()
    }

    /// Beim App-Start aufrufen (AppDelegate): öffnet den Monitor wieder und folgt Änderungen der Standortfreigabe.
    public static func resumeAtLaunch() async {
        let reminder = LocationCheckInReminder()
        // Ohne Erinnerung braucht der Start den Standortdienst nicht; `enable(at:)` holt alles nach.
        guard reminder.isEnabled else { return }
        // Erst abfragen (im Hintergrund), dann beobachten: Der Watcher legt seinen `CLLocationManager` auf dem
        // Main-Thread an, also erst, wenn der Standortdienst geantwortet hat. Änderungen dazwischen gehen nicht
        // verloren, weil iOS die Freigabe nach dem Anlegen einmal meldet.
        await reminder.refresh()
        AuthorizationWatcher.shared.observe {
            Task { await reminder.refresh() }
        }
    }

    /// Beim App-Start und nach jeder Änderung der Standortfreigabe: genaue Prüfung, wenn „Immer“ erlaubt ist,
    /// sonst die reine Region-Mitteilung.
    public func refresh() async {
        guard isEnabled else { return }
        let isAlways = await LocationAuthorization.isAlways()
        // Erst nach der Abfrage lesen: Währenddessen kann man die Erinnerung ausschalten oder das Gym ändern.
        guard isEnabled, let location else { return }
        let center = UNUserNotificationCenter.current()
        if isAlways {
            center.removePendingNotificationRequests(withIdentifiers: [CheckInNotification.identifier])
            await GymArrivalMonitor.shared.start(at: location)
        } else {
            await GymArrivalMonitor.shared.stop()
            try? await scheduleRegionNotification(at: location)
        }
    }

    /// Mitteilung „Im Gym?“, gleich für beide Wege.
    static var content: UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Im Gym?")
        content.body = String(localized: "Tippe, um dein Training zu starten.")
        content.sound = .default
        content.categoryIdentifier = CheckInNotification.categoryIdentifier
        return content
    }

    private func scheduleRegionNotification(at location: GymLocation) async throws {
        let center = UNUserNotificationCenter.current()
        let region = CLCircularRegion(
            center: CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude),
            radius: location.radius,
            identifier: CheckInNotification.identifier
        )
        region.notifyOnEntry = true
        region.notifyOnExit = false
        let trigger = UNLocationNotificationTrigger(region: region, repeats: true)
        // Gleiche Kennung ersetzt eine frühere Region; zur Sicherheit vorher ausdrücklich entfernen.
        center.removePendingNotificationRequests(withIdentifiers: [CheckInNotification.identifier])
        let request = UNNotificationRequest(identifier: CheckInNotification.identifier, content: Self.content, trigger: trigger)
        try await center.add(request)
    }

    public func disable() {
        defaults.set(false, forKey: Self.enabledKey)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [CheckInNotification.identifier])
        Task { await GymArrivalMonitor.shared.stop() }
    }

    /// Kategorie mit der Aktion „Training starten“ direkt an der Mitteilung.
    public static var category: UNNotificationCategory {
        let start = UNNotificationAction(
            identifier: CheckInNotification.startActionIdentifier,
            title: String(localized: "Training starten"),
            options: [.foreground]
        )
        return UNNotificationCategory(identifier: CheckInNotification.categoryIdentifier, actions: [start], intentIdentifiers: [])
    }

    /// Meldet die Kategorie nach, ohne andere (z. B. die der Erinnerungen) zu überschreiben.
    public static func registerCategory() {
        Task { @MainActor in
            let center = UNUserNotificationCenter.current()
            let existing = await center.notificationCategories()
            center.setNotificationCategories(existing.filter { $0.identifier != CheckInNotification.categoryIdentifier }.union([category]))
        }
    }
}

/// Fragt nach Standortzugriff „Immer“ und meldet jede Änderung der Freigabe (z. B. in den iOS-Einstellungen).
@MainActor
final class AuthorizationWatcher: NSObject, CLLocationManagerDelegate {
    static let shared = AuthorizationWatcher()

    private let manager = CLLocationManager()
    private var onChange: (@MainActor () -> Void)?

    override private init() {
        super.init()
        manager.delegate = self
    }

    /// iOS zeigt die Frage nach „Immer“ nur einmal; danach geht es nur noch in den Einstellungen.
    func requestAlways(onChange: @escaping @MainActor () -> Void) async {
        self.onChange = onChange
        let status = await LocationAuthorization.status()
        if status == .authorizedWhenInUse || status == .notDetermined {
            manager.requestAlwaysAuthorization()
        }
    }

    func observe(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.onChange?() }
    }
}

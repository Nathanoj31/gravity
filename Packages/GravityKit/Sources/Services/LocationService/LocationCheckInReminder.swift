import CoreLocation
import Foundation
import MapKit
import UserNotifications

/// Check-in-Erinnerung über eine ortsbasierte Mitteilung (`UNLocationNotificationTrigger`).
///
/// iOS überwacht die Region selbst, auch wenn Gravity beendet ist. Dafür reicht die Standortfreigabe
/// „Beim Verwenden der App“; dauerhafter Hintergrundzugriff ist nicht nötig.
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
                address: item.address?.shortAddress ?? item.address?.fullAddress ?? item.name ?? trimmed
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
        if CLLocationManager().authorizationStatus == .notDetermined {
            _ = try await currentLocation()
        }

        save(location)
        defaults.set(true, forKey: Self.enabledKey)
        Self.registerCategory()

        let content = UNMutableNotificationContent()
        content.title = String(localized: "Im Gym?")
        content.body = String(localized: "Tippe, um dein Training zu starten.")
        content.sound = .default
        content.categoryIdentifier = CheckInNotification.categoryIdentifier

        let region = CLCircularRegion(
            center: CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude),
            radius: location.radius,
            identifier: CheckInNotification.identifier
        )
        region.notifyOnEntry = true
        region.notifyOnExit = false
        let trigger = UNLocationNotificationTrigger(region: region, repeats: true)
        let request = UNNotificationRequest(identifier: CheckInNotification.identifier, content: content, trigger: trigger)
        try await center.add(request)
    }

    public func disable() {
        defaults.set(false, forKey: Self.enabledKey)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [CheckInNotification.identifier])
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

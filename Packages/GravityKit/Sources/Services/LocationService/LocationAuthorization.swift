import CoreLocation
import Dispatch

/// Liest die Standortfreigabe, ohne den Main-Thread anzuhalten.
///
/// Wichtig (Absturz 22.12.2026, Watchdog 0x8BADF00D „scene-update“): `CLLocationManager.authorizationStatus`
/// fragt den Standortdienst von iOS synchron. Antwortet der nicht (beobachtet eine Minute nach dem Neustart des
/// iPhones), steht der aufrufende Thread still, und iOS beendet Gravity nach 10 Sekunden. Deshalb die Freigabe
/// immer hier abfragen, nie direkt auf dem Main-Thread.
enum LocationAuthorization {
    /// Eigene Queue statt `Task.detached`: Eine hängende Abfrage soll keinen Thread von Swift Concurrency belegen.
    private static let queue = DispatchQueue(label: "gravity.location-authorization", qos: .userInitiated)

    static func status() async -> CLAuthorizationStatus {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: CLLocationManager().authorizationStatus)
            }
        }
    }

    /// Hat Gravity Standortzugriff „Immer“? Nur dann kann iOS Gravity bei Ankunft wecken.
    static func isAlways() async -> Bool {
        await status() == .authorizedAlways
    }
}

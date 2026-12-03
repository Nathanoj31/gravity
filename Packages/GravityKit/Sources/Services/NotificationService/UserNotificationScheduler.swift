import Foundation
import UserNotifications

/// Echte Implementierung über `UserNotifications`. Die Mitteilung kommt auch, wenn die App
/// im Hintergrund ist oder beendet wurde (WO-11). Fehlt die Erlaubnis, bleibt nur die Haptik in der App (NF-08).
@MainActor
public final class UserNotificationScheduler: NotificationScheduling {
    private static let restEndIdentifier = "gravity.rest-end"

    public init() {}

    public func requestAuthorization() async {
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    public func scheduleRestEnd(at date: Date, nextExercise: String?) {
        cancelRestEnd()
        let interval = date.timeIntervalSinceNow
        guard interval >= 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "Pause vorbei")
        if let nextExercise {
            content.body = String(localized: "Weiter mit \(nextExercise).")
        } else {
            content.body = String(localized: "Weiter geht’s mit dem nächsten Satz.")
        }
        content.sound = .default
        content.interruptionLevel = .active

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: Self.restEndIdentifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    public func cancelRestEnd() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.restEndIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.restEndIdentifier])
    }
}

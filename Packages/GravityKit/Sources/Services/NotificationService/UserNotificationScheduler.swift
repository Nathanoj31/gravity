import Foundation
import UserNotifications

/// Echte Implementierung über `UserNotifications`. Die Mitteilung kommt auch, wenn die App
/// im Hintergrund ist oder beendet wurde (WO-11). Fehlt die Erlaubnis, bleibt nur die Haptik in der App (NF-08).
@MainActor
public final class UserNotificationScheduler: NotificationScheduling {
    private static let restEndIdentifier = "gravity.rest-end"
    private static let maxTestIdentifier = "gravity.max-test"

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

    public func scheduleMaxTestReminder(at date: Date?) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.maxTestIdentifier])
        guard let date else { return }
        // Nie in der Vergangenheit und nie mitten in der Nacht: spätestens morgen um 17 Uhr.
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? date
        let day = max(calendar.startOfDay(for: date), tomorrow)
        guard let fireDate = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: day) else { return }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "Zeit für einen Max-Test")
        content.body = String(localized: "Wie viele Klimmzüge schaffst du heute? Teste deine Bestwerte und sieh deinen Fortschritt.")
        content.sound = .default

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.maxTestIdentifier, content: content, trigger: trigger), withCompletionHandler: nil)
    }
}

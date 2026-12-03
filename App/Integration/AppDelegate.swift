import LocationService
import UIKit
import UserNotifications

/// Nimmt Antippen auf Mitteilungen entgegen. Die Check-in-Erinnerung öffnet den Start-Dialog (SY-04),
/// startet aber nie selbst ein Training.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        LocationCheckInReminder.registerCategory()
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let category = response.notification.request.content.categoryIdentifier
        guard category == CheckInNotification.categoryIdentifier,
              response.actionIdentifier != UNNotificationDismissActionIdentifier
        else { return }
        await MainActor.run { LaunchRequests.shared.requestWorkout() }
    }

    /// Im Vordergrund zeigt nur die Check-in-Erinnerung ein Banner; das Pausenende meldet die App selbst.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        notification.request.content.categoryIdentifier == CheckInNotification.categoryIdentifier ? [.banner, .sound] : []
    }
}

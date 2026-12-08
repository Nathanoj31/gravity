import LocationService
import NotificationService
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
        guard response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
        switch category {
        case CheckInNotification.categoryIdentifier:
            await MainActor.run { LaunchRequests.shared.requestWorkout() }
        case WeekStoryNotification.categoryIdentifier:
            await MainActor.run { LaunchRequests.shared.requestWeekStory() }
        default:
            break
        }
    }

    /// Im Vordergrund zeigen Check-in und Wochen-Rückblick ein Banner; das Pausenende meldet die App selbst.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        switch notification.request.content.categoryIdentifier {
        case CheckInNotification.categoryIdentifier, WeekStoryNotification.categoryIdentifier: [.banner, .sound]
        default: []
        }
    }
}

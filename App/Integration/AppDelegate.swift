import Domain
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
        UNUserNotificationCenter.current().setNotificationCategories(
            ReminderNotification.categories.union([LocationCheckInReminder.category])
        )
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let content = response.notification.request.content
        let category = content.categoryIdentifier
        guard response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
        if let kind = ReminderNotification.kind(from: content.userInfo) {
            let action = response.actionIdentifier
            await ReminderResponses.handle(action, kind: kind)
            return
        }
        switch category {
        case CheckInNotification.categoryIdentifier:
            await MainActor.run { LaunchRequests.shared.requestWorkout() }
        case WeekStoryNotification.categoryIdentifier:
            await MainActor.run { LaunchRequests.shared.requestWeekStory() }
        default:
            break
        }
    }

    /// Im Vordergrund zeigen Erinnerungen, Check-in und Wochen-Rückblick ein Banner; das Pausenende meldet die App selbst.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let content = notification.request.content
        if ReminderNotification.kind(from: content.userInfo) != nil { return [.banner, .sound] }
        switch content.categoryIdentifier {
        case CheckInNotification.categoryIdentifier, WeekStoryNotification.categoryIdentifier: return [.banner, .sound]
        default: return []
        }
    }
}

/// Brücke von den Mitteilungs-Knöpfen zum `ReminderCenter` im AppContainer.
/// Kommt die Antwort, bevor der Container steht (Kaltstart), wartet sie, bis er den Handler setzt.
@MainActor
enum ReminderResponses {
    static var handler: (@MainActor (String, ReminderKind) async -> Void)? {
        didSet { flushPending() }
    }

    private static var pending: [(String, ReminderKind)] = []

    static func handle(_ action: String, kind: ReminderKind) async {
        guard let handler else {
            pending.append((action, kind))
            return
        }
        await handler(action, kind)
    }

    private static func flushPending() {
        guard let handler, !pending.isEmpty else { return }
        let queued = pending
        pending = []
        Task {
            for (action, kind) in queued {
                await handler(action, kind)
            }
        }
    }
}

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
        // Check-in am Gym: Monitor sofort wieder öffnen, falls iOS Gravity wegen der Ankunft geweckt hat.
        Task { await LocationCheckInReminder.resumeAtLaunch() }
        return true
    }

    // Wichtig (Absturz 15.12.2026, Watchdog 0x8BADF00D „scene-update“): Tippt man eine Mitteilung an, hält iOS
    // den Wechsel in den Vordergrund an, bis der Completion-Handler kommt – und der muss auf dem Main-Thread laufen.
    // Die frühere `async`-Variante rief ihn aus einem Hintergrund-Thread auf; laut Absturzprotokoll stand der
    // Main-Thread still, während iOS wartete, bis es Gravity nach 10 Sekunden beendete. Deshalb hier die Variante mit Handler, die ihn immer auf dem Main-Thread und
    // sofort aufruft. Die eigentliche Arbeit (Start-Dialog, Erinnerung abhaken) läuft danach weiter.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // iOS ruft den Delegate auf dem Main-Thread; der Handler wird nur dort aufgerufen.
        nonisolated(unsafe) let completion = completionHandler
        let content = response.notification.request.content
        let category = content.categoryIdentifier
        let action = response.actionIdentifier
        let reminderKind = ReminderNotification.kind(from: content.userInfo)
        Self.onMain {
            guard action != UNNotificationDismissActionIdentifier else {
                completion()
                return
            }
            if let reminderKind {
                guard Self.runsInBackground(action) else {
                    // Antippen oder „Starten“: Gravity kommt nach vorne. Erst iOS antworten, dann reagieren.
                    completion()
                    Task { await ReminderResponses.handle(action, kind: reminderKind) }
                    return
                }
                // „Erledigt“ / „Später“ laufen ohne Vordergrund: Arbeit abwarten, damit iOS die App
                // nicht vorher anhält. Der Handler kommt trotzdem auf dem Main-Thread.
                Task {
                    await ReminderResponses.handle(action, kind: reminderKind)
                    completion()
                }
                return
            }
            completion()
            switch category {
            case CheckInNotification.categoryIdentifier:
                LaunchRequests.shared.requestWorkout()
            case WeekStoryNotification.categoryIdentifier:
                LaunchRequests.shared.requestWeekStory()
            default:
                break
            }
        }
    }

    /// Im Vordergrund zeigen Erinnerungen, Check-in und Wochen-Rückblick ein Banner; das Pausenende meldet die App selbst.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        nonisolated(unsafe) let completion = completionHandler
        let content = notification.request.content
        let options: UNNotificationPresentationOptions
        if ReminderNotification.kind(from: content.userInfo) != nil {
            options = [.banner, .sound]
        } else {
            switch content.categoryIdentifier {
            case CheckInNotification.categoryIdentifier, WeekStoryNotification.categoryIdentifier: options = [.banner, .sound]
            default: options = []
            }
        }
        Self.onMain { completion(options) }
    }

    /// Knöpfe ohne `.foreground` (Abhaken, Später) – die App bleibt dabei im Hintergrund.
    private static func runsInBackground(_ action: String) -> Bool {
        action == ReminderNotification.checkAction || action == ReminderNotification.snoozeAction
    }

    /// Führt den Block auf dem Main-Thread aus: sofort, wenn iOS den Delegate schon dort aufruft (der Normalfall),
    /// sonst so bald wie möglich.
    nonisolated private static func onMain(_ work: @escaping @MainActor @Sendable () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { work() }
        } else {
            DispatchQueue.main.async { work() }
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

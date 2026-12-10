import Domain
import Foundation
import UserNotifications

/// Kategorien und Knöpfe der Erinnerungs-Mitteilungen (Varianten 3B und 3C vom 10.12.2026).
/// Lang drücken zeigt: Starten (Handstand, Samstag, Max-Test), Abhaken (Creatin, Handy weg), Später.
public enum ReminderNotification {
    public static let startAction = "gravity.reminder.action.start"
    public static let checkAction = "gravity.reminder.action.check"
    public static let snoozeAction = "gravity.reminder.action.snooze"
    /// Schlüssel in `userInfo` mit dem Rohwert der `ReminderKind`.
    public static let kindKey = "reminderKind"
    /// Kennungen verschobener Mitteilungen („In 30 Min erinnern“); bleiben beim Neuplanen erhalten.
    public static let snoozePrefix = "gravity.reminder-snooze."
    public static let snoozeMinutes = 30

    private static let categoryPrefix = "gravity.reminder."

    /// Kategorie je Art; Protein hat keine Knöpfe.
    public static func categoryIdentifier(for kind: ReminderKind) -> String {
        categoryPrefix + "category." + kind.rawValue
    }

    /// Liest die Art aus einer Mitteilung; `nil`, wenn sie keine Erinnerung ist.
    public static func kind(from userInfo: [AnyHashable: Any]) -> ReminderKind? {
        (userInfo[kindKey] as? String).flatMap(ReminderKind.init(rawValue:))
    }

    /// Alle Kategorien der Erinnerungen. Der AppDelegate meldet sie beim Start zusammen mit den übrigen an.
    public static var categories: Set<UNNotificationCategory> {
        let snooze = UNNotificationAction(identifier: snoozeAction, title: String(localized: "In 30 Min erinnern"))
        return Set(ReminderKind.allCases.map { kind in
            var actions: [UNNotificationAction] = []
            if kind.isStartable {
                let title = kind == .handstand ? String(localized: "Halte-Timer starten") : String(localized: "Starten")
                actions.append(UNNotificationAction(identifier: startAction, title: title, options: [.foreground]))
            }
            if kind.isCheckable {
                let title = kind == .creatine ? String(localized: "✓ Genommen") : String(localized: "✓ Erledigt")
                actions.append(UNNotificationAction(identifier: checkAction, title: title))
            }
            if kind != .protein {
                actions.append(snooze)
            }
            return UNNotificationCategory(identifier: categoryIdentifier(for: kind), actions: actions, intentIdentifiers: [])
        })
    }

}

/// Plant und entfernt Erinnerungs-Mitteilungen.
@MainActor
public protocol ReminderNotifying: AnyObject {
    /// Ersetzt alle geplanten Erinnerungen durch diese. Verschobene („Später“) bleiben, außer für `clearingSnoozes`.
    func replace(with reminders: [PlannedReminder], clearingSnoozes: Set<ReminderKind>) async
    /// Plant eine Erinnerung erneut in 30 Minuten.
    func snooze(_ kind: ReminderKind, title: String, body: String, now: Date)
}

/// Echte Implementierung über `UserNotifications`.
@MainActor
public final class UserReminderNotifier: ReminderNotifying {
    public init() {}

    public func replace(with reminders: [PlannedReminder], clearingSnoozes: Set<ReminderKind>) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let snoozes = clearingSnoozes.map { ReminderNotification.snoozePrefix + $0.rawValue }
        let outdated = pending.filter {
            // „gravity.max-test“: frühere eigene Max-Test-Mitteilung, jetzt Teil der Erinnerungen.
            $0.hasPrefix(PlannedReminder.identifierPrefix) || snoozes.contains($0) || $0 == "gravity.max-test"
        }
        center.removePendingNotificationRequests(withIdentifiers: outdated)
        // Bereits zugestellte Mitteilungen erledigter Sachen verschwinden aus der Mitteilungszentrale.
        let delivered = await center.deliveredNotifications()
            .filter { notification in
                guard let kind = ReminderNotification.kind(from: notification.request.content.userInfo) else { return false }
                return clearingSnoozes.contains(kind)
            }
            .map(\.request.identifier)
        center.removeDeliveredNotifications(withIdentifiers: delivered)

        for reminder in reminders {
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: reminder.identifier,
                content: content(kind: reminder.kind, title: reminder.title, body: reminder.body),
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    public func snooze(_ kind: ReminderKind, title: String, body: String, now: Date) {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(ReminderNotification.snoozeMinutes * 60), repeats: false)
        let request = UNNotificationRequest(
            identifier: ReminderNotification.snoozePrefix + kind.rawValue,
            content: content(kind: kind, title: title, body: body),
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    private func content(kind: ReminderKind, title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = ReminderNotification.categoryIdentifier(for: kind)
        content.userInfo = [ReminderNotification.kindKey: kind.rawValue]
        content.threadIdentifier = ReminderNotification.categoryIdentifier(for: kind)
        return content
    }
}

/// Attrappe für Tests und Previews.
@MainActor
public final class PreviewReminderNotifier: ReminderNotifying {
    public private(set) var scheduled: [PlannedReminder] = []
    public private(set) var snoozed: [ReminderKind] = []
    public private(set) var clearedSnoozes: Set<ReminderKind> = []

    public init() {}

    public func replace(with reminders: [PlannedReminder], clearingSnoozes: Set<ReminderKind>) async {
        scheduled = reminders
        clearedSnoozes.formUnion(clearingSnoozes)
        snoozed.removeAll { clearingSnoozes.contains($0) }
    }

    public func snooze(_ kind: ReminderKind, title: String, body: String, now: Date) {
        snoozed.append(kind)
    }
}

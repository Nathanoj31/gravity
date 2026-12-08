import Foundation

/// Lokale Mitteilungen für das Pausenende (WO-11). Features und `WorkoutSession` kennen nur
/// dieses Protokoll; die echte Implementierung steckt der `AppContainer` zusammen.
@MainActor
public protocol NotificationScheduling: AnyObject {
    /// Fragt einmalig nach der Erlaubnis für Mitteilungen. Weitere Aufrufe zeigen keinen Dialog.
    func requestAuthorization() async
    /// Plant die Mitteilung zum Pausenende und ersetzt eine bereits geplante.
    func scheduleRestEnd(at date: Date, nextExercise: String?)
    func cancelRestEnd()
    /// Plant die Erinnerung an den nächsten Max-Test (CA-09) und ersetzt eine bereits geplante; `nil` entfernt sie.
    func scheduleMaxTestReminder(at date: Date?)
    /// Plant die Mitteilung zum Wochen-Rückblick (Sonntagabend) und ersetzt eine bereits geplante.
    func scheduleWeekStory(at date: Date, title: String, body: String)
    /// Entfernt eine geplante, noch nicht zugestellte Wochen-Rückblick-Mitteilung.
    func cancelWeekStory()
}

/// Kennung der Wochen-Rückblick-Mitteilung. Ein Antippen öffnet die Story (AppDelegate).
public enum WeekStoryNotification {
    public static let categoryIdentifier = "gravity.week-story"
}

/// Attrappe für Previews und Tests: merkt sich nur den geplanten Zeitpunkt.
@MainActor
public final class PreviewNotificationScheduler: NotificationScheduling {
    public private(set) var scheduledRestEnd: Date?
    public private(set) var scheduledWeekStory: Date?

    public init() {}

    public func requestAuthorization() async {}

    public func scheduleRestEnd(at date: Date, nextExercise: String?) {
        scheduledRestEnd = date
    }

    public func cancelRestEnd() {
        scheduledRestEnd = nil
    }

    public func scheduleWeekStory(at date: Date, title: String, body: String) {
        scheduledWeekStory = date
    }

    public func cancelWeekStory() {
        scheduledWeekStory = nil
    }

    public private(set) var scheduledMaxTest: Date?

    public func scheduleMaxTestReminder(at date: Date?) {
        scheduledMaxTest = date
    }
}

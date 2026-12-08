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
}

/// Attrappe für Previews und Tests: merkt sich nur den geplanten Zeitpunkt.
@MainActor
public final class PreviewNotificationScheduler: NotificationScheduling {
    public private(set) var scheduledRestEnd: Date?

    public init() {}

    public func requestAuthorization() async {}

    public func scheduleRestEnd(at date: Date, nextExercise: String?) {
        scheduledRestEnd = date
    }

    public func cancelRestEnd() {
        scheduledRestEnd = nil
    }

    public private(set) var scheduledMaxTest: Date?

    public func scheduleMaxTestReminder(at date: Date?) {
        scheduledMaxTest = date
    }
}

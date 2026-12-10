import Domain
import Foundation
import Observation

/// Wünsche von außerhalb der Oberfläche: Kurzbefehl, Check-in-Mitteilung (SY-03, SY-04).
/// Der `RootView` beobachtet `pendingStart` und öffnet den Start-Dialog bzw. das laufende Training.
@MainActor
@Observable
final class LaunchRequests {
    static let shared = LaunchRequests()

    private(set) var pendingStart: WorkoutStart?
    /// Antippen der Sonntags-Mitteilung: Wochen-Rückblick öffnen.
    private(set) var pendingWeekStory = false
    /// Knopf „Starten“ an einer Erinnerungs-Mitteilung.
    private(set) var pendingReminderStart: ReminderKind?

    func requestWorkout(_ start: WorkoutStart = .free) {
        pendingStart = start
    }

    func requestWeekStory() {
        pendingWeekStory = true
    }

    func requestReminderStart(_ kind: ReminderKind) {
        pendingReminderStart = kind
    }

    /// Liefert den offenen Start-Wunsch einer Erinnerung einmal aus.
    func consumeReminderStart() -> ReminderKind? {
        defer { pendingReminderStart = nil }
        return pendingReminderStart
    }

    /// Liefert den offenen Story-Wunsch einmal aus.
    func consumeWeekStory() -> Bool {
        defer { pendingWeekStory = false }
        return pendingWeekStory
    }

    /// Liefert den offenen Wunsch einmal aus.
    func consume() -> WorkoutStart? {
        defer { pendingStart = nil }
        return pendingStart
    }
}

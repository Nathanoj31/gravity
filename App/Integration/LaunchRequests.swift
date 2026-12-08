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

    func requestWorkout(_ start: WorkoutStart = .free) {
        pendingStart = start
    }

    func requestWeekStory() {
        pendingWeekStory = true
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

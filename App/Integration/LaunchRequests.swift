import Foundation
import Observation

/// Wünsche von außerhalb der Oberfläche: Kurzbefehl, Check-in-Mitteilung (SY-03, SY-04).
/// Der `RootView` beobachtet `pendingStart` und öffnet den Start-Dialog bzw. das laufende Training.
@MainActor
@Observable
final class LaunchRequests {
    static let shared = LaunchRequests()

    private(set) var pendingStart: WorkoutStart?

    func requestWorkout(_ start: WorkoutStart = .free) {
        pendingStart = start
    }

    /// Liefert den offenen Wunsch einmal aus.
    func consume() -> WorkoutStart? {
        defer { pendingStart = nil }
        return pendingStart
    }
}

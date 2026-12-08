import HealthKit
import SwiftUI
import WatchKit

/// Gravity auf der Apple Watch: aktueller Satz, Haken, Digital Crown, Pause und Puls (WA-01 bis WA-05).
///
/// Das iPhone führt das Training; die Watch zeigt den Stand und schickt Befehle zurück.
@main
struct GravityWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            WatchRootView(model: WatchWorkoutModel.shared)
        }
    }
}

/// Startet das iPhone ein Training, öffnet es die App hier über eine Workout-Konfiguration.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        Task { @MainActor in
            WatchWorkoutModel.shared.startHeartRate()
        }
    }
}

import AppIntents
import LiveActivityService
import SwiftUI
import WidgetKit

/// Widget-Extension von Gravity. Enthält bisher nur die Live Activity des Trainings (SY-01, SY-02).
@main
struct GravityLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
    }
}

/// Die Buttons der Live Activity nutzen Intents aus dem Package `LiveActivityService`.
struct GravityLiveActivityIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [LiveActivityIntentsPackage.self]
    }
}

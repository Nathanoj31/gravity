import AppIntents
import LiveActivityService
import SwiftUI
import WidgetKit

/// Widget-Extension von Gravity: Live Activity des Trainings (SY-01, SY-02) und Homescreen-Widget (SY-06).
@main
struct GravityLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
        HomeWidget()
        UpNextWidget()
        WeekGoalWidget()
        OccupancyWidget()
        GtGLiveActivity()
        GtGCounterWidget()
        GtGRingWidget()
        GtGDotsWidget()
        GtGTimelineWidget()
    }
}

/// Die Buttons der Live Activity nutzen Intents aus dem Package `LiveActivityService`.
struct GravityLiveActivityIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [LiveActivityIntentsPackage.self]
    }
}

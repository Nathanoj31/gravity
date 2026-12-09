import Analytics
import Domain
import Foundation
import GymOccupancyService
import HomeWidgetService
import Persistence
import SwiftData

/// Schreibt den Stand für das Homescreen-Widget (SY-06) in die App Group.
///
/// Aufgerufen nach jedem Training und wenn die App in den Hintergrund geht; so übernimmt das Widget
/// auch ein geändertes Wochenziel oder einen anderen Club. Ohne App Group passiert nichts.
extension AppContainer {
    func refreshHomeWidget() {
        let store = HomeWidgetStore()
        guard store.isAvailable else { return }
        let workouts = (try? modelContainer.mainContext.fetch(GravityQueries.finishedWorkouts)) ?? []
        let analytics = WorkoutAnalytics.cached(workouts)
        let defaults = UserDefaults.standard
        let weeklyTarget = defaults.object(forKey: AnalyticsSettings.weeklyTargetKey) as? Int ?? AnalyticsSettings.defaultWeeklyTarget
        let showsOccupancy = defaults.object(forKey: GymSettings.isOccupancyEnabledKey) as? Bool ?? true
        var snapshot = HomeWidgetSnapshot(
            workoutDates: analytics.digests.map(\.startedAt),
            weeklyTarget: weeklyTarget,
            showsOccupancy: showsOccupancy,
            clubID: FitnessFirstOccupancyService.storedClubID,
            calendar: analytics.calendar
        )
        snapshot.restDays = PlannedRestDays.load(from: defaults).storage
        store.save(snapshot)
    }
}

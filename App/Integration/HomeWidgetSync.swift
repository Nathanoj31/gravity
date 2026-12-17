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
        // Gleiche Anlässe (Trainingsende, Hintergrund, App-Start) gelten auch für den Überblick auf der Watch.
        refreshWatchDashboard()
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
        let goal = WeeklyGoalContext.load(from: defaults)
        snapshot.goalPlan = goal.plan.storage
        snapshot.activities = analytics.activityLog(goal).storage(calendar: analytics.calendar)
        snapshot.upNext = upNextForWidget()
        store.save(snapshot)
    }

    /// Nächster Plan-Tag nach derselben Regel wie die Home-Karte (`UpNextPlanDay`).
    private func upNextForWidget() -> HomeWidgetUpNext? {
        let plans = (try? modelContainer.mainContext.fetch(GravityQueries.activePlans)) ?? []
        guard let upNext = UpNextPlanDay.find(in: plans) else { return nil }
        let exercises = upNext.day.orderedExercises
        return HomeWidgetUpNext(
            planName: upNext.plan.name,
            dayName: upNext.day.name,
            dayID: upNext.day.id,
            exerciseCount: exercises.count,
            setCount: exercises.reduce(0) { $0 + $1.workingSetCount },
            doneName: upNext.doneToday?.name,
            doneDate: upNext.doneToday == nil ? nil : upNext.plan.lastFinishedWorkout?.workout.startedAt
        )
    }
}

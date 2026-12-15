import Analytics
import DesignSystem
import Domain
import Foundation
import GymOccupancyService
import OSLog
import Persistence
import SwiftData
import WatchLink
import WorkoutSession

/// Baut den Überblick für die Apple Watch ohne laufendes Training (Heute, Woche, Gym, letztes Training)
/// und schickt ihn per WatchConnectivity.
///
/// Gleiche Quellen wie Home-Karte und Homescreen-Widget: `UpNextPlanDay`, zusammengesetztes Wochenziel,
/// Session-Score. Die Auslastung lädt die Watch selbst live; hier kommen nur Club und Öffnungszeiten mit.
extension AppContainer {
    func refreshWatchDashboard() {
        let context = modelContainer.mainContext
        let workouts = (try? context.fetch(GravityQueries.finishedWorkouts)) ?? []
        let analytics = WorkoutAnalytics.cached(workouts)
        let plans = (try? context.fetch(GravityQueries.activePlans)) ?? []
        let today = WatchDashboardMapper.today(plans: plans, analytics: analytics)
        let week = WatchDashboardMapper.week(analytics: analytics)
        let lastWorkout = WatchDashboardMapper.lastWorkout(analytics: analytics)
        let openingHours = openingHours
        // Laufende Aktualisierung abbrechen, damit kein älterer Stand nach einem neueren ankommt.
        watchDashboardTask?.cancel()
        watchDashboardTask = Task { [watch] in
            let hours = await openingHours.openingHours(forceRefresh: false)
            guard !Task.isCancelled else { return }
            let gym = WatchDashboardMapper.gym(hours: hours)
            watch.send(WatchDashboard(today: today, week: week, gym: gym, lastWorkout: lastWorkout))
        }
    }

    /// Start-Knopf der Watch: Training mit diesem Plan-Tag ohne Rückfrage starten (kein Spind).
    /// Läuft schon eines, bleibt es; die Watch zeigt dann einfach das laufende.
    func startWorkoutFromWatch(planDayID: UUID) {
        guard !session.isActive, let day = try? plans.planDay(withID: planDayID) else { return }
        do {
            _ = try session.start(lockerNumber: nil, blueprint: WorkoutBlueprint(day: day))
        } catch {
            // Die Watch setzt „Startet …“ nach 15 s selbst zurück; hier nur festhalten, warum.
            Logger(subsystem: "Gravity", category: "Watch").error("Start von der Watch fehlgeschlagen: \(error.localizedDescription)")
        }
    }
}

@MainActor
enum WatchDashboardMapper {
    private static let weekdayNames = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]

    // MARK: Heute

    static func today(plans: [Plan], analytics: WorkoutAnalytics, now: Date = .now) -> WatchDashboard.Today? {
        guard let upNext = UpNextPlanDay.find(in: plans, now: now) else { return nil }
        let days = upNext.plan.orderedDays.map { planDay($0, analytics: analytics) }
        return WatchDashboard.Today(
            planName: upNext.plan.name,
            day: planDay(upNext.day, analytics: analytics),
            scheduledDate: upNext.date,
            days: days,
            doneName: upNext.doneToday?.name,
            doneDate: upNext.doneToday == nil ? nil : upNext.plan.lastFinishedWorkout?.workout.startedAt
        )
    }

    private static func planDay(_ day: PlanDay, analytics: WorkoutAnalytics) -> WatchDashboard.PlanDay {
        let exercises = day.orderedExercises.map { entry in
            WatchDashboard.Exercise(name: entry.exercise?.name ?? String(localized: "Übung"), sets: setSummary(entry))
        }
        let weekday = day.weekdays.sorted { ($0 + 5) % 7 < ($1 + 5) % 7 }.first.map { weekdayNames[($0 - 1) % 7] }
        return WatchDashboard.PlanDay(
            id: day.id,
            name: day.name,
            exercises: exercises,
            minutes: minutes(for: day, analytics: analytics),
            weekday: weekday
        )
    }

    /// Kurzfassung wie im Plan-Detail, nur enger: „4×6“, „3×8–10“, sonst „3 Sätze“.
    private static func setSummary(_ entry: PlanExercise) -> String {
        let working = entry.orderedSets.filter { $0.type != .warmup }
        guard !working.isEmpty else { return "" }
        let reps: String? = if let range = entry.effectiveRepRange {
            range.lower == range.upper ? "\(range.lower)" : "\(range.lower)–\(range.upper)"
        } else {
            span(working.compactMap(\.targetReps))
        }
        guard let reps else { return GravityFormat.count(working.count, "Satz", "Sätze") }
        return "\(working.count)×\(reps)"
    }

    private static func span(_ values: [Int]) -> String? {
        guard let low = values.min(), let high = values.max() else { return nil }
        return low == high ? "\(low)" : "\(low)–\(high)"
    }

    /// Dauer wie bei den letzten Malen dieses Tags, sonst grob 2,5 Minuten je Arbeitssatz.
    private static func minutes(for day: PlanDay, analytics: WorkoutAnalytics) -> Int? {
        let recent = analytics.workouts.filter { $0.planDay?.id == day.id }.suffix(3)
        if !recent.isEmpty {
            let average = recent.reduce(0) { $0 + $1.duration() } / Double(recent.count)
            return Int((average / 300).rounded()) * 5
        }
        let sets = day.orderedExercises.reduce(0) { $0 + $1.workingSetCount }
        guard sets > 0 else { return nil }
        return max(Int((Double(sets) * 2.5 / 5).rounded()) * 5, 5)
    }

    // MARK: Woche

    static func week(analytics: WorkoutAnalytics, now: Date = .now) -> WatchDashboard.Week {
        let context = WeeklyGoalContext.load()
        let goal = analytics.weeklyGoal(context, now: now)
        let streak = analytics.streaks(context, now: now)
        let parts = goal.parts.filter { $0.target > 0 }.map {
            WatchDashboard.Part(key: $0.activity.key, name: $0.activity.name, done: $0.done, target: $0.target)
        }
        let weekStart = analytics.calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        return WatchDashboard.Week(streakWeeks: streak.current, parts: parts, isReached: goal.isReached, weekStart: weekStart)
    }

    // MARK: Gym

    static func gym(hours: GymOpeningHours?, now: Date = .now, calendar: Calendar = .current) -> WatchDashboard.Gym {
        let showsOccupancy = UserDefaults.standard.object(forKey: GymSettings.isOccupancyEnabledKey) as? Bool ?? true
        let start = calendar.startOfDay(for: now)
        let days: [WatchDashboard.DayHours] = (0..<8).compactMap { offset in
            guard let hours, let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let value = hours.hours(on: day, calendar: calendar) else { return nil }
            return WatchDashboard.DayHours(
                day: day,
                opens: value.opens,
                closes: value.closes,
                isSpecial: hours.specialHours(on: day, calendar: calendar) != nil
            )
        }
        return WatchDashboard.Gym(showsOccupancy: showsOccupancy, clubID: FitnessFirstOccupancyService.storedClubID, hours: days)
    }

    // MARK: Letztes Training

    static func lastWorkout(analytics: WorkoutAnalytics) -> WatchDashboard.LastWorkout? {
        guard let workout = analytics.workouts.last, let digest = analytics.digest(for: workout.id) else { return nil }
        let defaults = UserDefaults.standard
        let target = defaults.object(forKey: AnalyticsSettings.weeklyTargetKey) as? Int ?? AnalyticsSettings.defaultWeeklyTarget
        let review = analytics.review(for: workout.id)
        let items = review?.items ?? []
        return WatchDashboard.LastWorkout(
            title: workout.displayTitle,
            startedAt: workout.startedAt,
            minutes: Int((digest.duration / 60).rounded()),
            score: analytics.sessionScore(for: workout.id, weeklyTarget: target),
            sets: digest.workingSets,
            volume: digest.volume,
            records: items.filter(\.isRecord).map { WatchDashboard.Record(exercise: $0.exerciseName, value: best($0)) },
            exercises: items.map { WatchDashboard.Comparison(exercise: $0.exerciseName, best: best($0), trend: trend($0.trend)) },
            comparedTo: review?.comparedTo
        )
    }

    private static func best(_ item: WorkoutReview.Item) -> String {
        guard let values = item.best else { return "–" }
        return SetValuesFormat.describe(values, kind: item.kind, includesRIR: false)
            .replacingOccurrences(of: " kg", with: "")
            .replacingOccurrences(of: " × ", with: "×")
    }

    private static func trend(_ trend: WorkoutReview.Trend) -> WatchDashboard.Comparison.Trend {
        switch trend {
        case .better: .better
        case .same: .same
        case .worse: .worse
        case .new: .new
        }
    }
}

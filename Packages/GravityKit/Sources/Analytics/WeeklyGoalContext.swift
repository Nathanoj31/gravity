import Domain
import Foundation
import InsightsEngine
import Persistence

/// Alles, was Wochenziel und Serie außer den Trainings brauchen: Wochenraster, geplante Ruhetage, GtG-Tagesziel.
///
/// Views bauen ihn aus ihren `@AppStorage`-Werten, damit Änderungen sofort neu zeichnen.
public struct WeeklyGoalContext: Hashable, Sendable {
    public var plan: WeeklyGoalPlan
    public var restDays: PlannedRestDays
    /// GtG-Sätze, ab denen ein GtG-Tag im Wochenziel zählt.
    public var gtgSetsPerDay: Int

    public init(plan: WeeklyGoalPlan, restDays: PlannedRestDays = PlannedRestDays(), gtgSetsPerDay: Int = GtGSettings.standard.setsPerDay) {
        self.plan = plan
        self.restDays = restDays
        self.gtgSetsPerDay = max(gtgSetsPerDay, 1)
    }

    /// Aus den gespeicherten Texten der `@AppStorage`-Werte.
    public init(planStorage: String, restDaysStorage: String, gtgSettings: Data?, legacyGymTarget: Int = AnalyticsSettings.defaultWeeklyTarget) {
        self.init(
            plan: WeeklyGoalPlan(storage: planStorage, legacyGymTarget: legacyGymTarget),
            restDays: PlannedRestDays(storage: restDaysStorage),
            gtgSetsPerDay: gtgSettings.map(GtGSettings.init(data:))?.setsPerDay ?? GtGSettings.standard.setsPerDay
        )
    }

    public static func load(from defaults: UserDefaults = .standard) -> WeeklyGoalContext {
        WeeklyGoalContext(
            plan: .load(from: defaults),
            restDays: .load(from: defaults),
            gtgSetsPerDay: GtGSettings.load(from: defaults).setsPerDay
        )
    }

    public func rule(calendar: Calendar) -> WeeklyGoalRule {
        WeeklyGoalRule(plan: plan, restDays: restDays, calendar: calendar)
    }

    /// Schlüssel für Caches.
    var cacheKey: String {
        "\(plan.storage)|\(restDays.storage)|\(gtgSetsPerDay)"
    }
}

public extension WorkoutAnalytics {
    /// Erledigte Bausteine je Tag: Gym aus den gezählten Trainings, Zuhause-Einheiten mit Inhalt je Vorlage,
    /// GtG nur an Tagen mit erreichtem Tagesziel (darunter nur als Zuhause-Tag für den Kalender).
    func activityLog(gtgSetsPerDay: Int) -> ActivityLog {
        var log = ActivityLog()
        for digest in digests {
            log.add(.gym, on: digest.startedAt, calendar: calendar)
        }
        var gtgSets: [Date: Int] = [:]
        for workout in allWorkouts where workout.trainingKind != .gym && !workout.isEmptySession {
            switch workout.trainingKind {
            case .gym:
                break
            case .home:
                if let id = workout.routineID {
                    log.add(.routine(id), on: workout.startedAt, calendar: calendar)
                } else {
                    log.markHomeDay(workout.startedAt, calendar: calendar)
                }
            case .gtg:
                gtgSets[calendar.startOfDay(for: workout.startedAt), default: 0] += workout.loggedSets.count
            }
        }
        for (day, sets) in gtgSets {
            if sets >= max(gtgSetsPerDay, 1) {
                log.add(.gtg, on: day, calendar: calendar)
            } else {
                log.markHomeDay(day, calendar: calendar)
            }
        }
        return log
    }

    func activityLog(_ context: WeeklyGoalContext) -> ActivityLog {
        activityLog(gtgSetsPerDay: context.gtgSetsPerDay)
    }

    /// Stand des Wochenziels in der Woche von `now`.
    func weeklyGoal(_ context: WeeklyGoalContext, now: Date) -> CompositeGoalProgress {
        context.rule(calendar: calendar).progress(containing: now, log: activityLog(context))
    }

    /// Serie nach dem zusammengesetzten Wochenziel (Regel 6C).
    func streaks(_ context: WeeklyGoalContext, now: Date) -> StreakResult {
        context.rule(calendar: calendar).streaks(log: activityLog(context), now: now)
    }
}

import Domain
import Foundation
import InsightsEngine
import Persistence
import ProgressionEngine
import StrengthEngine

/// Abzeichen aus Trainings und Skill-Fortschritt (AN-16).
///
/// Übersetzt die gespeicherten Modelle in eine `MilestoneInput` für den `MilestoneEvaluator`.
/// Ansichten nutzen `cached(...)`, damit Home und Zusammenfassung nicht bei jedem Neuzeichnen rechnen.
@MainActor
public struct MilestoneReport {
    /// Alle Abzeichen in Katalog-Reihenfolge.
    public let milestones: [Milestone]
    /// Skills mit mindestens einer trainierten Stufe; nur deren Skill-Abzeichen zeigt die Übersicht.
    public let startedSkillIDs: Set<String>

    /// - Parameter exercises: Übungen mit Skill-Stufe (`GravityQueries.skillExercises`); andere werden ignoriert.
    /// - Parameter goal: Wochenziel für die Serien-Abzeichen, nach denselben Regeln wie die Serie auf Home.
    public init(analytics: WorkoutAnalytics, exercises: [Exercise], goal: WeeklyGoalContext) {
        let skills = SkillReport(exercises: exercises)
        let sessions = Self.sessionsByStage(exercises)
        let input = MilestoneInput(
            digests: analytics.digests,
            weeklyTarget: max(goal.plan.gymTarget, 1),
            firstSkillReps: Self.firstReps(sessions),
            skillStageDates: skills.skills.flatMap(Self.stageDates),
            completedSkillDates: skills.skills.compactMap { $0.isComplete ? Self.stageDates($0).max() : nil },
            weeklyGoal: (goal.rule(calendar: analytics.calendar), analytics.activityLog(goal))
        )
        milestones = MilestoneEvaluator(calendar: analytics.calendar).evaluate(input)
        startedSkillIDs = Set(skills.skills.filter(\.isStarted).map(\.skill.id))
    }

    /// Erreichte Abzeichen, neueste zuerst.
    public var achieved: [Milestone] {
        milestones.filter(\.isAchieved).sorted { ($0.achievedAt ?? .distantPast) > ($1.achievedAt ?? .distantPast) }
    }

    /// Abzeichen, die die Übersicht zeigt: Skill-Abzeichen nur für begonnene Skills oder wenn schon erreicht.
    public var visible: [Milestone] {
        milestones.filter { milestone in
            guard let skillID = milestone.definition.skillID else { return true }
            return milestone.isAchieved || startedSkillIDs.contains(skillID)
        }
    }

    /// Abzeichen, die mit dem Training ab `start` erreicht wurden (für die Zusammenfassung).
    public func achieved(since start: Date) -> [Milestone] {
        milestones.filter { ($0.achievedAt ?? .distantPast) >= start }
    }

    /// Das offene Abzeichen mit dem größten Fortschritt, als „Nächstes Ziel“.
    public var next: Milestone? {
        visible
            .filter { !$0.isAchieved && $0.progress > 0 }
            .max { $0.progress < $1.progress }
    }

    // MARK: - Skills

    private static func sessionsByStage(_ exercises: [Exercise]) -> [String: [ExerciseSession]] {
        var sessions: [String: [ExerciseSession]] = [:]
        for exercise in exercises {
            guard let stage = exercise.skillStageRaw else { continue }
            sessions[stage, default: []] += ExerciseHistory(exercise: exercise).sessions
        }
        return sessions
    }

    /// Erste saubere Wiederholung ohne Hilfe; bei Halte-Stufen mindestens `MilestoneCatalog.firstHoldSeconds`.
    private static func firstReps(_ sessions: [String: [ExerciseSession]]) -> [String: Date] {
        var result: [String: Date] = [:]
        for (stageID, stageSessions) in sessions {
            guard let stage = SkillCatalog.stage(withID: stageID) else { continue }
            let goal = stage.skill.stages[stage.index].goal
            let minimum: Double = switch goal.metric {
            case .reps: 1
            case .hold: MilestoneCatalog.firstHoldSeconds
            }
            let first = stageSessions
                .sorted { $0.date < $1.date }
                .first { session in SkillEvaluator.qualifyingValues(goal: goal, in: session).contains { $0 >= minimum } }
            if let first {
                result[stageID] = first.date
            }
        }
        return result
    }

    /// Datum je erreichter Stufe. Stufen, die nur über eine spätere Stufe als erreicht gelten,
    /// bekommen deren Datum.
    private static func stageDates(_ progress: SkillProgress) -> [Date] {
        var dates: [Date] = []
        var later: Date?
        for stage in progress.stages.reversed() {
            guard case .achieved(let date) = stage.state else { continue }
            let resolved = date ?? later
            if let resolved {
                dates.append(resolved)
                later = resolved
            }
        }
        return dates
    }
}

public extension MilestoneReport {
    /// Abzeichen aus dem gemeinsamen Cache, neu gerechnet bei geändertem Verlauf, Wochenziel, Ruhetagen oder Skill-Übungen.
    static func cached(
        _ workouts: [Workout],
        exercises: [Exercise],
        goal: WeeklyGoalContext,
        cache: AnalyticsCache = .shared
    ) -> MilestoneReport {
        cache.value("milestones-\(goal.cacheKey)-\(exercises.count)", for: workouts) { workouts in
            MilestoneReport(analytics: .cached(workouts, cache: cache), exercises: exercises, goal: goal)
        }
    }
}

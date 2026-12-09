import Domain
import Foundation
import InsightsEngine
import Persistence
import ProgressionEngine
import StrengthEngine

/// Auswertungen über alle abgeschlossenen Trainings (AN-04 bis AN-09, AN-13).
///
/// Übersetzt die gespeicherten Modelle einmal in `WorkoutDigest`s und reicht sie an die Engines weiter.
/// Die Views erzeugen diesen Typ aus einer `@Query` und lesen nur noch fertige Werte.
///
/// **Eine Quelle für alle Zahlen:** `workouts` und `digests` enthalten nur, was als Training zählt
/// (`Workout.countsAsTraining`: Gym-Training mit mindestens einem Satz). Spaziergänge aus Health
/// und abgebrochene, leere Trainings tauchen in keiner Kennzahl auf.
///
/// Begriffe in der App:
/// - **Training**: eine einzelne Einheit (Session). Mehrere am selben Tag zählen einzeln.
/// - **Trainingstag**: ein Tag mit mindestens einem Training. Wochenziel und Serie zählen Trainingstage.
@MainActor
public struct WorkoutAnalytics {
    /// Gezählte Trainings, älteste zuerst.
    public let workouts: [Workout]
    /// Kennzahlen je Training in derselben Reihenfolge.
    public let digests: [WorkoutDigest]
    /// Alle abgeschlossenen Trainings, auch Cardio draußen aus Health; nur für Cardio-Summen.
    public let allWorkouts: [Workout]
    public let calendar: Calendar

    public init(workouts: [Workout], calendar: Calendar = .gravity) {
        let finished = workouts
            .filter { $0.endedAt != nil }
            .sorted { $0.startedAt < $1.startedAt }
        let counted = finished.filter(\.countsAsTraining)
        allWorkouts = finished
        self.workouts = counted
        self.calendar = calendar
        digests = Self.makeDigests(counted)
    }

    // MARK: - Kennzahlen je Training

    /// Bestleistungen zählen gegenüber allen früheren Einheiten derselben Übung.
    private static func makeDigests(_ workouts: [Workout]) -> [WorkoutDigest] {
        let finder = PersonalRecordFinder()
        var history: [UUID: [ExerciseSession]] = [:]
        return workouts.map { workout in
            var records = 0
            var muscleSessions: [(session: ExerciseSession, muscles: [MuscleGroup: MuscleRole])] = []
            for entry in workout.orderedExercises {
                guard let exercise = entry.exercise, let session = entry.exerciseSession,
                      !session.countedSets.isEmpty else { continue }
                let previous = history[exercise.id, default: []]
                records += finder.newRecords(in: session, history: previous).count
                history[exercise.id, default: []].append(session)
                muscleSessions.append((session, MuscleStatus.muscleRoles(of: exercise)))
            }
            let load = MuscleVolumeCalculator().load(of: muscleSessions)
            let totals = workout.totals
            return WorkoutDigest(
                id: workout.id,
                startedAt: workout.startedAt,
                duration: workout.duration(),
                volume: totals.volume,
                workingSets: totals.workingSets,
                setsPerMuscle: load.mapValues(\.sets),
                personalRecords: records,
                planDayID: workout.planDay?.id,
                isGymSession: workout.isGymSession
            )
        }
    }

    public func digest(for workoutID: UUID) -> WorkoutDigest? {
        digests.first { $0.id == workoutID }
    }

    // MARK: - Zeiträume

    public func digests(in interval: DateInterval) -> [WorkoutDigest] {
        digests.filter { interval.contains($0.startedAt) }
    }

    /// Kennzahlen eines Zeitraums, inklusive Trainingstagen.
    public func stats(in interval: DateInterval) -> PeriodStats {
        PeriodStats(digests(in: interval), calendar: calendar)
    }

    /// Fortschritt zum Wochenziel in der Woche von `date`. Geplante Ruhetage senken das Ziel, wenn sonst zu wenige
    /// Tage frei bleiben (`PlannedRestDays`).
    public func weeklyGoal(target: Int, restDays: PlannedRestDays = PlannedRestDays(), now: Date) -> WeeklyGoalProgress {
        let interval = week(containing: now)
        let weekTarget = restDays.weeklyTarget(target, week: interval, calendar: calendar)
        return WeeklyGoalProgress(stats: stats(in: interval), target: weekTarget)
    }

    public func week(containing date: Date) -> DateInterval {
        calendar.dateInterval(of: .weekOfYear, for: date) ?? DateInterval(start: date, duration: 7 * 86_400)
    }

    public func month(containing date: Date) -> DateInterval {
        calendar.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 30 * 86_400)
    }

    /// Volumen der letzten `count` Wochen bis einschließlich der Woche von `now`, älteste zuerst.
    public func weeklyVolumes(weeks count: Int, now: Date) -> [Double] {
        weeklyValues(weeks: count, now: now) { PeriodStats($0).volume }
    }

    /// Ein Wert je Woche, älteste zuerst.
    public func weeklyValues(weeks count: Int, now: Date, value: ([WorkoutDigest]) -> Double) -> [Double] {
        (0..<max(count, 0)).reversed().map { offset in
            let date = calendar.date(byAdding: .weekOfYear, value: -offset, to: now) ?? now
            return value(digests(in: week(containing: date)))
        }
    }

    public func weeklyReview(containing date: Date) -> WeeklyReview {
        WeeklyReview(digests: digests, weekContaining: date, calendar: calendar)
    }

    // MARK: - Gym-Kalender (AN-05)

    /// Serie in Wochen mit erreichtem Ziel an Trainingstagen.
    /// Geplante Ruhetage brechen sie nicht.
    public func streaks(weeklyTarget: Int, restDays: PlannedRestDays = PlannedRestDays(), now: Date) -> StreakResult {
        StreakCalculator(weeklyTarget: weeklyTarget, restDays: restDays, calendar: calendar)
            .streaks(for: digests.map(\.startedAt), now: now)
    }

    /// Trainings je Tag.
    public var heatmap: [Date: Int] {
        StreakCalculator(calendar: calendar).heatmap(for: digests.map(\.startedAt))
    }

    /// Trainingstage mit Anzahl, Dauer und Volumen für den Trainingskalender.
    public var trainingDays: [Date: TrainingDay] {
        TrainingCalendar(calendar: calendar).days(from: digests)
    }

    public var trainingTime: TrainingTimeDistribution {
        TrainingTimeDistribution(digests: digests, calendar: calendar)
    }

    /// Cardio-Dauer (s) und -Distanz (m) in einem Zeitraum (AN-10).
    /// Zählt auch Läufe und Radfahrten draußen aus Apple Health mit.
    public func cardioTotals(in interval: DateInterval) -> (seconds: Double, meters: Double) {
        allWorkouts.filter { interval.contains($0.startedAt) }.reduce((0.0, 0.0)) { result, workout in
            let totals = workout.totals
            return (result.0 + totals.cardioSeconds, result.1 + totals.cardioMeters)
        }
    }

    // MARK: - Session-Score (AN-08)

    /// Score 0–100 eines Trainings (requirements.md 4.7).
    ///
    /// `nil` für Kurz- und Testeinheiten (`WorkoutDigest.isShortSession`): ein „Starke Einheit“ nach
    /// zwei Minuten wäre nicht glaubwürdig.
    public func sessionScore(for workoutID: UUID, weeklyTarget: Int) -> Int? {
        guard let index = digests.firstIndex(where: { $0.id == workoutID }) else { return nil }
        let digest = digests[index]
        guard !digest.isShortSession else { return nil }
        let earlier = digests[..<index]
        // Gleiche Trainingstage: gleicher Plan-Tag, bei freien Trainings die letzten Trainings.
        let comparable = earlier.filter { digest.planDayID == nil || $0.planDayID == digest.planDayID }
        let week = week(containing: digest.startedAt)
        let workoutsThisWeek = digests[...index].filter { week.contains($0.startedAt) }.count
        let planned = plannedSets(for: workouts[index])
        let input = SessionScore.Input(
            volume: digest.volume,
            previousVolumes: comparable.suffix(4).map(\.volume),
            plannedSets: planned,
            completedPlannedSets: planned.map { min(digest.workingSets, $0) },
            personalRecords: digest.personalRecords,
            workoutsThisWeek: workoutsThisWeek,
            weeklyTarget: weeklyTarget
        )
        return SessionScore().score(input)
    }

    private func plannedSets(for workout: Workout) -> Int? {
        guard let day = workout.planDay else { return nil }
        let total = day.orderedExercises.reduce(0) { $0 + $1.workingSetCount }
        return total > 0 ? total : nil
    }

    // MARK: - Deload-Hinweis (AN-13)

    /// Gründe für einen Deload, z. B. stagnierendes 1RM bei Hauptübungen oder geplante Deload-Woche.
    public func deloadReasons(plans: [Plan], now: Date) -> [DeloadReason] {
        let weekAgo = now.addingTimeInterval(-7 * 86_400)
        let recentRIR: [(rir: Int, target: Int)] = workouts
            .filter { $0.startedAt >= weekAgo }
            .flatMap { workout in
                workout.orderedExercises.flatMap { entry -> [(rir: Int, target: Int)] in
                    guard let target = targetRIR(for: entry) else { return [] }
                    return entry.loggedSets
                        .filter(\.countsTowardStatistics)
                        .compactMap { set in set.values.rir.map { (rir: $0, target: target) } }
                }
            }
        let isDeloadWeek = plans.contains { $0.activeMesocycle?.week(at: now)?.isDeload == true }
        return DeloadAdvisor().reasons(
            oneRepMaxHistory: mainExerciseOneRepMaxes(now: now),
            weeklyRIR: recentRIR,
            isPlannedDeloadWeek: isDeloadWeek
        )
    }

    /// Ziel-RIR aus dem Plan-Tag, sonst von der Übung.
    private func targetRIR(for entry: WorkoutExercise) -> Int? {
        if let planned = entry.workout?.planDay?.orderedExercises.first(where: { $0.exercise?.id == entry.exercise?.id }) {
            return planned.effectiveTargetRIR
        }
        return entry.exercise?.targetRIR
    }

    /// Hauptübungen = die bis zu fünf am häufigsten trainierten Gewicht-Übungen der letzten acht Wochen.
    private func mainExerciseOneRepMaxes(now: Date) -> [[Double]] {
        let start = now.addingTimeInterval(-56 * 86_400)
        var sessions: [UUID: [ExerciseSession]] = [:]
        for workout in workouts where workout.startedAt >= start {
            for entry in workout.orderedExercises where entry.exercise?.kind == .weightReps {
                guard let id = entry.exercise?.id, let session = entry.exerciseSession else { continue }
                sessions[id, default: []].append(session)
            }
        }
        let rule = OneRepMax()
        return sessions.values
            .sorted { $0.count > $1.count }
            .prefix(5)
            .map { $0.compactMap { rule.best(in: $0) } }
    }
}

/// Einstellungen der Auswertungen, gespeichert in `UserDefaults`.
public enum AnalyticsSettings {
    /// Trainingstage pro Woche für Serie und Wochenziel (AN-05).
    public static let weeklyTargetKey = "analytics.weeklyTarget"
    public static let defaultWeeklyTarget = 3
}

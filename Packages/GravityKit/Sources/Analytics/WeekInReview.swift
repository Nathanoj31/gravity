import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine

/// Wochen-Rückblick als Story: ein Mini-Wrapped für eine Kalenderwoche (Montag bis Sonntag, AN-06).
///
/// Zählt wie alle Auswertungen nur gezählte Trainings (`WorkoutAnalytics.digests`);
/// nur Cardio-Strecken kommen wie im Jahresrückblick aus allen Trainings.
public struct WeekInReview: Hashable, Sendable {
    /// Eine Übung mit neuer Bestleistung in dieser Woche.
    public struct Record: Hashable, Sendable {
        public var exercise: String
        /// Arten der Bestleistung, wichtigste zuerst.
        public var kinds: [PersonalRecordKind]
        /// Bester Satz der Woche (Gewicht normiert in kg), falls Gewicht und Wdh. vorliegen.
        public var weight: Double?
        public var reps: Int?
        /// Bestes geschätztes 1RM der Woche (kg).
        public var oneRepMax: Double?
        public var date: Date
    }

    /// Die Übung mit dem meisten Volumen der Woche.
    public struct ExerciseHighlight: Hashable, Sendable {
        public var name: String
        public var sets: Int
        public var volume: Double
        public var sessions: Int
    }

    /// Montag 0:00 der Woche.
    public var weekStart: Date
    /// Kalenderwoche nach ISO 8601.
    public var weekNumber: Int
    public var stats: PeriodStats
    /// Dieselben Kennzahlen für die Vorwoche.
    public var previous: PeriodStats
    public var weeklyTarget: Int
    /// Trainings je Tag, Index 0 = Montag.
    public var dailyWorkouts: [Int]
    public var records: [Record]
    /// Meisttrainierte Muskeln nach gewichteten Sätzen (höchstens fünf).
    public var topMuscles: [YearInReview.MuscleHighlight]
    /// Gewichtete Sätze je Muskel in der Vorwoche, für den Vergleich beim Muskel der Woche.
    public var previousSetsPerMuscle: [MuscleGroup: Double]
    public var topExercise: ExerciseHighlight?
    public var heaviestLift: YearInReview.LiftHighlight?
    public var longestSession: YearInReview.SessionHighlight?
    public var cardioMeters: Double
    public var cardioSeconds: Double
    /// Wochen in Folge mit erreichtem Ziel, diese Woche eingeschlossen, falls sie es schafft.
    public var streakWeeks: Int

    /// Sonntag der Woche (letzter Tag).
    public func weekEnd(calendar: Calendar = .gravity) -> Date {
        calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
    }

    public var isGoalReached: Bool {
        stats.trainingDays >= weeklyTarget
    }

    public var volumeChange: Double? {
        Comparison.change(stats.volume, from: previous.volume)
    }

    public var durationChange: Double? {
        Comparison.change(stats.duration, from: previous.duration)
    }

    /// Veränderung der Sätze beim Muskel der Woche gegenüber der Vorwoche (absolut).
    public var topMuscleSetChange: Double? {
        guard let top = topMuscles.first else { return nil }
        return top.sets - (previousSetsPerMuscle[top.muscle] ?? 0)
    }
}

public extension WorkoutAnalytics {
    /// Die Woche, um die es gerade geht: montags die vergangene, sonst die laufende.
    ///
    /// Der Rückblick erscheint sonntags, wenn die Woche fast vorbei ist, und bleibt bis Montag sichtbar.
    func storyWeek(now: Date = .now) -> DateInterval {
        let weekday = calendar.component(.weekday, from: now)
        // Calendar: 2 = Montag.
        let reference = weekday == 2 ? calendar.date(byAdding: .day, value: -1, to: now) ?? now : now
        return week(containing: reference)
    }

    /// Rückblick auf die Woche von `date` oder `nil`, wenn es darin kein Training gibt.
    /// Geplante Ruhetage senken das Wochenziel und brechen die Serie nicht (`PlannedRestDays`).
    func weekInReview(
        containing date: Date,
        weeklyTarget: Int,
        restDays: PlannedRestDays = PlannedRestDays.load()
    ) -> WeekInReview? {
        let interval = week(containing: date)
        let weekDigests = digests(in: interval)
        guard !weekDigests.isEmpty,
              let previousStart = calendar.date(byAdding: .day, value: -7, to: interval.start)
        else { return nil }
        let previousDigests = digests(in: DateInterval(start: previousStart, end: interval.start))
        let weekWorkouts = workouts.filter { interval.contains($0.startedAt) }

        let current = PeriodStats(weekDigests, calendar: calendar)
        let previous = PeriodStats(previousDigests, calendar: calendar)
        let exercises = Self.weekExercises(weekWorkouts)
        let longest = weekDigests.max { $0.duration < $1.duration }.map { digest in
            YearInReview.SessionHighlight(
                date: digest.startedAt,
                title: weekWorkouts.first { $0.id == digest.id }?.title,
                volume: digest.volume,
                duration: digest.duration
            )
        }
        let cardio = cardioTotals(in: interval)
        let lastMoment = min(interval.end.addingTimeInterval(-1), max(.now, interval.start))
        let streak = StreakCalculator(weeklyTarget: weeklyTarget, restDays: restDays, calendar: calendar)
            .streaks(for: digests.map(\.startedAt), now: lastMoment)

        return WeekInReview(
            weekStart: interval.start,
            weekNumber: calendar.component(.weekOfYear, from: interval.start),
            stats: current,
            previous: previous,
            weeklyTarget: max(restDays.weeklyTarget(weeklyTarget, week: interval, calendar: calendar), 1),
            dailyWorkouts: dailyWorkouts(weekDigests, weekStart: interval.start),
            records: records(in: interval),
            topMuscles: Self.topMuscles(current.setsPerMuscle),
            previousSetsPerMuscle: previous.setsPerMuscle,
            topExercise: exercises.top,
            heaviestLift: exercises.heaviest,
            longestSession: longest,
            cardioMeters: cardio.meters,
            cardioSeconds: cardio.seconds,
            streakWeeks: streak.current
        )
    }

    /// Trainings je Tag, Index 0 = Montag.
    private func dailyWorkouts(_ digests: [WorkoutDigest], weekStart: Date) -> [Int] {
        var daily = Array(repeating: 0, count: 7)
        for digest in digests {
            let day = calendar.dateComponents([.day], from: weekStart, to: digest.startedAt).day ?? 0
            if daily.indices.contains(day) { daily[day] += 1 }
        }
        return daily
    }

    /// Meisttrainierte Muskeln mit Anteil an allen gewichteten Sätzen, höchstens fünf.
    private static func topMuscles(_ sets: [MuscleGroup: Double]) -> [YearInReview.MuscleHighlight] {
        let total = sets.values.reduce(0, +)
        guard total > 0 else { return [] }
        return sets
            .sorted { lhs, rhs in lhs.value == rhs.value ? lhs.key.rawValue < rhs.key.rawValue : lhs.value > rhs.value }
            .prefix(5)
            .map { YearInReview.MuscleHighlight(muscle: $0.key, sets: $0.value, share: $0.value / total) }
    }

    // MARK: - Bestleistungen

    /// Neue Bestleistungen in `interval`, je Übung zusammengefasst, wichtigste zuerst.
    ///
    /// Vergleicht wie die Kennzahlen je Training jede Einheit mit allen früheren derselben Übung.
    private func records(in interval: DateInterval) -> [WeekInReview.Record] {
        let finder = PersonalRecordFinder()
        let rule = OneRepMax()
        var history: [UUID: [ExerciseSession]] = [:]
        var found: [UUID: WeekInReview.Record] = [:]
        // Bester Satz je Übung: nach geschätztem 1RM, bei vielen Wdh. ohne Schätzung nach Gewicht.
        var bestScore: [UUID: Double] = [:]
        for workout in workouts where workout.startedAt < interval.end {
            for entry in workout.orderedExercises {
                guard let exercise = entry.exercise, let session = entry.exerciseSession,
                      !session.countedSets.isEmpty else { continue }
                defer { history[exercise.id, default: []].append(session) }
                guard interval.contains(workout.startedAt) else { continue }
                let kinds = finder.newRecords(in: session, history: history[exercise.id, default: []])
                guard !kinds.isEmpty else { continue }
                var record = found[exercise.id]
                    ?? WeekInReview.Record(exercise: exercise.name, kinds: [], date: workout.startedAt)
                let earlierKinds = record.kinds
                record.kinds = Self.recordOrder.filter { kinds.contains($0) || earlierKinds.contains($0) }
                record.date = workout.startedAt
                for set in session.countedSets {
                    guard let weight = session.normalizedWeight(of: set), let reps = set.values.reps, reps > 0 else { continue }
                    let estimate = rule.estimate(weight: weight, reps: reps)
                    let score = estimate ?? weight
                    guard score > bestScore[exercise.id, default: 0] else { continue }
                    bestScore[exercise.id] = score
                    record.weight = weight
                    record.reps = reps
                    record.oneRepMax = estimate ?? record.oneRepMax
                }
                found[exercise.id] = record
            }
        }
        return found.values.sorted { lhs, rhs in
            lhs.kinds.count == rhs.kinds.count ? lhs.date < rhs.date : lhs.kinds.count > rhs.kinds.count
        }
    }

    /// Reihenfolge, in der Bestleistungen genannt werden: was sich am meisten nach Kraft anfühlt, zuerst.
    private static let recordOrder: [PersonalRecordKind] = [
        .bestOneRepMax, .heaviestWeight, .longestHold, .mostReps, .bestSetVolume, .bestSessionVolume,
    ]

    // MARK: - Übungen

    private static func weekExercises(
        _ workouts: [Workout]
    ) -> (top: WeekInReview.ExerciseHighlight?, heaviest: YearInReview.LiftHighlight?) {
        var highlights: [UUID: WeekInReview.ExerciseHighlight] = [:]
        var heaviest: YearInReview.LiftHighlight?
        for workout in workouts {
            for entry in workout.orderedExercises {
                guard let exercise = entry.exercise, let session = entry.exerciseSession,
                      !session.countedSets.isEmpty else { continue }
                var current = highlights[exercise.id]
                    ?? WeekInReview.ExerciseHighlight(name: exercise.name, sets: 0, volume: 0, sessions: 0)
                current.sets += session.countedSets.count
                current.volume += session.volume
                current.sessions += 1
                highlights[exercise.id] = current
                for set in session.countedSets {
                    guard let weight = session.normalizedWeight(of: set), let reps = set.values.reps, reps > 0,
                          weight > (heaviest?.weight ?? 0) else { continue }
                    heaviest = YearInReview.LiftHighlight(exercise: exercise.name, weight: weight, reps: reps, date: session.date)
                }
            }
        }
        let top = highlights.values.max { lhs, rhs in
            lhs.volume == rhs.volume ? lhs.sets < rhs.sets : lhs.volume < rhs.volume
        }
        return (top, heaviest)
    }
}

/// Einstellungen und Merker des Wochen-Rückblicks, gespeichert in `UserDefaults`.
public enum WeekStorySettings {
    /// Mitteilung am Sonntagabend (Schalter in den Einstellungen).
    public static let isReminderEnabledKey = "weekStory.isReminderEnabled"
    /// Wochenbeginn (Sekunden seit 1970) der zuletzt angesehenen oder ausgeblendeten Story.
    /// Für diese Woche zeigt Home keine Karte mehr.
    public static let lastSeenWeekKey = "weekStory.lastSeenWeek"
    /// Uhrzeit der Mitteilung am Sonntag.
    public static let reminderHour = 19

    public static func markSeen(_ weekStart: Date, defaults: UserDefaults = .standard) {
        defaults.set(weekStart.timeIntervalSince1970, forKey: lastSeenWeekKey)
    }
}

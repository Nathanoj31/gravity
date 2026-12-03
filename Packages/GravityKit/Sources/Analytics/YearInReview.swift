import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine

/// Gravity Wrapped: Jahresrückblick als Karten-Story (AN-12).
public struct YearInReview: Hashable, Sendable {
    public struct ExerciseHighlight: Hashable, Sendable {
        public var name: String
        public var sessions: Int
        /// Bestes geschätztes 1RM im Jahr (kg), falls Gewicht und Wiederholungen vorliegen.
        public var bestOneRepMax: Double?

        public init(name: String, sessions: Int, bestOneRepMax: Double? = nil) {
            self.name = name
            self.sessions = sessions
            self.bestOneRepMax = bestOneRepMax
        }
    }

    public var year: Int
    public var workouts: Int
    public var hours: Double
    public var volume: Double
    public var workingSets: Int
    public var personalRecords: Int
    /// Meistgemachte Übungen, häufigste zuerst (höchstens fünf).
    public var topExercises: [ExerciseHighlight]
    /// Längste Serie an Wochen mit erreichtem Wochenziel.
    public var longestStreakWeeks: Int
    /// 1 = Montag … 7 = Sonntag.
    public var favoriteWeekday: Int?
    public var favoriteHour: Int?
    /// Monat mit den meisten Trainings (1–12).
    public var busiestMonth: Int?
    public var cardioMeters: Double
}

public extension WorkoutAnalytics {
    /// Jahre mit mindestens einem Training, neuestes zuerst.
    var reviewYears: [Int] {
        Array(Set(workouts.map { calendar.component(.year, from: $0.startedAt) })).sorted(by: >)
    }

    /// Rückblick auf ein Kalenderjahr oder `nil`, wenn es darin kein Training gibt.
    func yearInReview(_ year: Int, weeklyTarget: Int) -> YearInReview? {
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = calendar.date(byAdding: .year, value: 1, to: start)
        else { return nil }
        let interval = DateInterval(start: start, end: end)
        let yearDigests = digests(in: interval)
        guard !yearDigests.isEmpty else { return nil }
        let yearWorkouts = workouts.filter { interval.contains($0.startedAt) }

        let streak = StreakCalculator(weeklyTarget: weeklyTarget, calendar: calendar)
            .streaks(for: yearDigests.map(\.startedAt), now: end.addingTimeInterval(-1))
        let time = TrainingTimeDistribution(digests: yearDigests, calendar: calendar)
        let favoriteWeekday = time.byWeekday.max { lhs, rhs in
            lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value
        }?.key
        var months: [Int: Int] = [:]
        for digest in yearDigests {
            months[calendar.component(.month, from: digest.startedAt), default: 0] += 1
        }
        let busiestMonth = months.max { lhs, rhs in lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value }?.key

        return YearInReview(
            year: year,
            workouts: yearDigests.count,
            hours: yearDigests.reduce(0) { $0 + $1.duration } / 3_600,
            volume: yearDigests.reduce(0) { $0 + $1.volume },
            workingSets: yearDigests.reduce(0) { $0 + $1.workingSets },
            personalRecords: yearDigests.reduce(0) { $0 + $1.personalRecords },
            topExercises: Self.topExercises(in: yearWorkouts),
            longestStreakWeeks: streak.longest,
            favoriteWeekday: favoriteWeekday,
            favoriteHour: time.favoriteHour,
            busiestMonth: busiestMonth,
            cardioMeters: yearWorkouts.reduce(0) { $0 + $1.totals.cardioMeters }
        )
    }

    private static func topExercises(in workouts: [Workout]) -> [YearInReview.ExerciseHighlight] {
        var sessions: [UUID: YearInReview.ExerciseHighlight] = [:]
        let rule = OneRepMax()
        for workout in workouts {
            for entry in workout.orderedExercises {
                guard let exercise = entry.exercise, let session = entry.exerciseSession,
                      !session.countedSets.isEmpty else { continue }
                var current = sessions[exercise.id] ?? YearInReview.ExerciseHighlight(name: exercise.name, sessions: 0)
                current.sessions += 1
                if let best = rule.best(in: session) {
                    current.bestOneRepMax = max(current.bestOneRepMax ?? 0, best)
                }
                sessions[exercise.id] = current
            }
        }
        let sorted = sessions.values.sorted { lhs, rhs in
            lhs.sessions == rhs.sessions ? lhs.name < rhs.name : lhs.sessions > rhs.sessions
        }
        return Array(sorted.prefix(5))
    }
}

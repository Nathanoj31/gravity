import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine

/// Gravity Wrapped: Jahresrückblick als Story mit Vollbild-Seiten (AN-12).
/// Dieselbe Auswertung gibt es für einen Monat (Monats-Wrapped, AN-22): dann ist `month` gesetzt.
public struct YearInReview: Hashable, Sendable {
    public struct ExerciseHighlight: Hashable, Sendable {
        public var name: String
        public var sessions: Int
        /// Bestes geschätztes 1RM im Jahr (kg), falls Gewicht und Wiederholungen vorliegen.
        public var bestOneRepMax: Double?
        /// Arbeitsvolumen der Übung im Jahr (kg, normiert).
        public var volume: Double
        /// Gesamtzahl gezählter Sätze im Jahr.
        public var sets: Int

        public init(name: String, sessions: Int, bestOneRepMax: Double? = nil, volume: Double = 0, sets: Int = 0) {
            self.name = name
            self.sessions = sessions
            self.bestOneRepMax = bestOneRepMax
            self.volume = volume
            self.sets = sets
        }
    }

    /// Ein Muskel und sein Anteil an allen gewichteten Sätzen des Jahres.
    public struct MuscleHighlight: Hashable, Sendable {
        public var muscle: MuscleGroup
        public var sets: Double
        /// 0…1
        public var share: Double
    }

    /// Der schwerste Einzelsatz des Jahres.
    public struct LiftHighlight: Hashable, Sendable {
        public var exercise: String
        public var weight: Double
        public var reps: Int
        public var date: Date
    }

    /// Ein herausragendes Training (größtes Volumen oder längste Dauer).
    public struct SessionHighlight: Hashable, Sendable {
        public var date: Date
        public var title: String?
        public var volume: Double
        public var duration: TimeInterval
    }

    /// Größter Kraftzuwachs einer Übung: erstes gegen bestes geschätztes 1RM im Jahr.
    public struct ProgressHighlight: Hashable, Sendable {
        public var exercise: String
        public var startOneRepMax: Double
        public var bestOneRepMax: Double

        /// Zuwachs als Anteil, z. B. 0,18 = +18 %.
        public var gain: Double { startOneRepMax > 0 ? bestOneRepMax / startOneRepMax - 1 : 0 }
    }

    /// Trainingstyp des Jahres, wie eine Persönlichkeit im Rückblick.
    public enum Persona: String, CaseIterable, Hashable, Sendable {
        case recordHunter
        case metronome
        case legDayLover
        case upperBodyFan
        case earlyBird
        case nightOwl
        case allRounder
    }

    public var year: Int
    /// Monat (1–12) beim Monats-Wrapped, `nil` beim Jahresrückblick.
    public var month: Int?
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
    /// Tage mit mindestens einem Training.
    public var trainingDays: Int = 0
    /// Trainings je Monat, Index 0 = Januar.
    public var monthlyWorkouts: [Int] = Array(repeating: 0, count: 12)
    /// Trainings je Wochentag, Index 0 = Montag.
    public var weekdayWorkouts: [Int] = Array(repeating: 0, count: 7)
    /// Meisttrainierte Muskeln nach gewichteten Sätzen (höchstens fünf).
    public var topMuscles: [MuscleHighlight] = []
    /// Anteil gewichteter Sätze je Körperregion (Summe 1).
    public var regionShares: [BodyRegion: Double] = [:]
    public var heaviestLift: LiftHighlight?
    public var biggestSession: SessionHighlight?
    public var longestSession: SessionHighlight?
    public var strongestProgress: ProgressHighlight?
    /// Trainings im Vorjahr (bzw. Vormonat), falls es dort welche gab.
    public var previousYearWorkouts: Int?
    public var firstWorkout: Date?
    /// Länge des Zeitraums in Tagen, beim laufenden Zeitraum bis heute.
    public var dayCount = 365

    public var isMonth: Bool {
        month != nil
    }

    /// Durchschnittliche Trainingsdauer in Sekunden.
    public var averageDuration: TimeInterval {
        workouts > 0 ? hours * 3_600 / Double(workouts) : 0
    }

    /// Veränderung der Trainingsanzahl gegenüber dem Vorjahr als Anteil, z. B. 0,25 = +25 %.
    public var changeToPreviousYear: Double? {
        guard let previous = previousYearWorkouts, previous > 0 else { return nil }
        return Double(workouts) / Double(previous) - 1
    }

    /// Auffälligste Eigenschaft des Jahres, in fester Reihenfolge geprüft.
    public var persona: Persona {
        let lower = regionShares[.lowerBody] ?? 0
        let upper = regionShares[.upperBody] ?? 0
        if workouts >= 6, Double(personalRecords) >= Double(workouts) * 0.5 { return .recordHunter }
        if longestStreakWeeks >= 8 { return .metronome }
        if lower >= 0.42 { return .legDayLover }
        if upper >= 0.72 { return .upperBodyFan }
        if let hour = favoriteHour, hour < 9 { return .earlyBird }
        if let hour = favoriteHour, hour >= 20 { return .nightOwl }
        return .allRounder
    }
}

public extension WorkoutAnalytics {
    /// Jahre mit mindestens einem Training, neuestes zuerst.
    var reviewYears: [Int] {
        Array(Set(workouts.map { calendar.component(.year, from: $0.startedAt) })).sorted(by: >)
    }

    /// Monate mit mindestens einem gezählten Training, neuester zuerst.
    var reviewMonths: [ReviewMonth] {
        let months = Set(digests.map {
            ReviewMonth(year: calendar.component(.year, from: $0.startedAt), month: calendar.component(.month, from: $0.startedAt))
        })
        return months.sorted(by: >)
    }

    /// Rückblick auf ein Kalenderjahr oder `nil`, wenn es darin kein Training gibt.
    func yearInReview(_ year: Int, weeklyTarget: Int, restDays: PlannedRestDays = PlannedRestDays.load()) -> YearInReview? {
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) else { return nil }
        return review(from: start, length: .year, month: nil, weeklyTarget: weeklyTarget, restDays: restDays)
    }

    /// Monats-Wrapped (AN-22): dieselbe Auswertung für einen Kalendermonat; `nil` ohne Training darin.
    func monthInReview(_ month: ReviewMonth, weeklyTarget: Int, restDays: PlannedRestDays = PlannedRestDays.load()) -> YearInReview? {
        guard let start = calendar.date(from: DateComponents(year: month.year, month: month.month, day: 1)) else { return nil }
        return review(from: start, length: .month, month: month.month, weeklyTarget: weeklyTarget, restDays: restDays)
    }

    /// Auswertung eines Jahres (`length` = `.year`) oder Monats (`.month`, dann mit `month`).
    private func review(
        from start: Date,
        length: Calendar.Component,
        month: Int?,
        weeklyTarget: Int,
        restDays: PlannedRestDays
    ) -> YearInReview? {
        let year = calendar.component(.year, from: start)
        guard let end = calendar.date(byAdding: length, value: 1, to: start),
              let previousStart = calendar.date(byAdding: length, value: -1, to: start)
        else { return nil }
        let interval = DateInterval(start: start, end: end)
        let yearDigests = digests(in: interval)
        guard !yearDigests.isEmpty else { return nil }
        let yearWorkouts = workouts.filter { interval.contains($0.startedAt) }

        let streak = StreakCalculator(weeklyTarget: weeklyTarget, restDays: restDays, calendar: calendar)
            .streaks(for: yearDigests.map(\.startedAt), now: end.addingTimeInterval(-1))
        let time = TrainingTimeDistribution(digests: yearDigests, calendar: calendar)
        var months = Array(repeating: 0, count: 12)
        for digest in yearDigests {
            months[calendar.component(.month, from: digest.startedAt) - 1] += 1
        }
        let previousCount = digests(in: DateInterval(start: previousStart, end: start)).count
        let exercises = Self.exerciseStats(in: yearWorkouts)
        let muscles = Self.muscleStats(in: yearDigests)

        var review = YearInReview(
            year: year,
            month: month,
            workouts: yearDigests.count,
            hours: yearDigests.reduce(0) { $0 + $1.duration } / 3_600,
            volume: yearDigests.reduce(0) { $0 + $1.volume },
            workingSets: yearDigests.reduce(0) { $0 + $1.workingSets },
            personalRecords: yearDigests.reduce(0) { $0 + $1.personalRecords },
            topExercises: exercises.top,
            longestStreakWeeks: streak.longest,
            favoriteWeekday: Self.maxKey(time.byWeekday),
            favoriteHour: time.favoriteHour,
            busiestMonth: Self.maxKey(Dictionary(uniqueKeysWithValues: months.enumerated().map { ($0.offset + 1, $0.element) })),
            cardioMeters: yearWorkouts.reduce(0) { $0 + $1.totals.cardioMeters }
        )
        review.trainingDays = Set(yearDigests.map { calendar.startOfDay(for: $0.startedAt) }).count
        review.monthlyWorkouts = months
        review.weekdayWorkouts = (1...7).map { time.byWeekday[$0] ?? 0 }
        review.topMuscles = muscles.top
        review.regionShares = muscles.regions
        review.heaviestLift = exercises.heaviest
        review.strongestProgress = exercises.progress
        review.previousYearWorkouts = previousCount > 0 ? previousCount : nil
        review.firstWorkout = yearDigests.map(\.startedAt).min()
        let today = calendar.startOfDay(for: .now)
        let countedEnd = interval.contains(today) ? today : end
        review.dayCount = max((calendar.dateComponents([.day], from: start, to: countedEnd).day ?? 1) + (interval.contains(today) ? 1 : 0), 1)
        let sessions = Self.sessionHighlights(yearDigests, workouts: yearWorkouts)
        review.biggestSession = sessions.biggest
        review.longestSession = sessions.longest
        return review
    }

    private static func sessionHighlights(
        _ digests: [WorkoutDigest],
        workouts: [Workout]
    ) -> (biggest: YearInReview.SessionHighlight?, longest: YearInReview.SessionHighlight?) {
        let titles = Dictionary(workouts.map { ($0.id, $0.title) }) { first, _ in first }
        let highlight = { (digest: WorkoutDigest) in
            YearInReview.SessionHighlight(
                date: digest.startedAt,
                title: titles[digest.id].flatMap { $0 },
                volume: digest.volume,
                duration: digest.duration
            )
        }
        let biggest = digests.max { $0.volume < $1.volume }.flatMap { $0.volume > 0 ? highlight($0) : nil }
        return (biggest, digests.max { $0.duration < $1.duration }.map(highlight))
    }

    private static func maxKey(_ counts: [Int: Int]) -> Int? {
        counts.filter { $0.value > 0 }
            .max { lhs, rhs in lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value }?.key
    }

    private struct ExerciseStats {
        var top: [YearInReview.ExerciseHighlight]
        var heaviest: YearInReview.LiftHighlight?
        var progress: YearInReview.ProgressHighlight?
    }

    private static func exerciseStats(in workouts: [Workout]) -> ExerciseStats {
        var highlights: [UUID: YearInReview.ExerciseHighlight] = [:]
        var firstOneRepMax: [UUID: (date: Date, value: Double)] = [:]
        var heaviest: YearInReview.LiftHighlight?
        let rule = OneRepMax()
        for workout in workouts {
            for entry in workout.orderedExercises {
                guard let exercise = entry.exercise, let session = entry.exerciseSession,
                      !session.countedSets.isEmpty else { continue }
                var current = highlights[exercise.id] ?? YearInReview.ExerciseHighlight(name: exercise.name, sessions: 0)
                current.sessions += 1
                current.volume += session.volume
                current.sets += session.countedSets.count
                if let best = rule.best(in: session) {
                    current.bestOneRepMax = max(current.bestOneRepMax ?? 0, best)
                    // Die früheste Einheit mit 1RM ist der Ausgangswert für den Zuwachs.
                    if firstOneRepMax[exercise.id].map({ session.date < $0.date }) ?? true {
                        firstOneRepMax[exercise.id] = (session.date, best)
                    }
                }
                highlights[exercise.id] = current
                for set in session.countedSets {
                    guard let weight = session.normalizedWeight(of: set), let reps = set.values.reps, reps > 0 else { continue }
                    if weight > (heaviest?.weight ?? 0) {
                        heaviest = YearInReview.LiftHighlight(exercise: exercise.name, weight: weight, reps: reps, date: session.date)
                    }
                }
            }
        }
        let sorted = highlights.values.sorted { lhs, rhs in
            lhs.sessions == rhs.sessions ? lhs.name < rhs.name : lhs.sessions > rhs.sessions
        }
        let progress = highlights.compactMap { id, highlight -> YearInReview.ProgressHighlight? in
            guard highlight.sessions >= 3, let start = firstOneRepMax[id]?.value, let best = highlight.bestOneRepMax,
                  best > start else { return nil }
            return YearInReview.ProgressHighlight(exercise: highlight.name, startOneRepMax: start, bestOneRepMax: best)
        }
        .max { $0.gain < $1.gain }
        return ExerciseStats(top: Array(sorted.prefix(5)), heaviest: heaviest, progress: progress)
    }

    private static func muscleStats(in digests: [WorkoutDigest]) -> (top: [YearInReview.MuscleHighlight], regions: [BodyRegion: Double]) {
        var sets: [MuscleGroup: Double] = [:]
        for digest in digests {
            sets.merge(digest.setsPerMuscle, uniquingKeysWith: +)
        }
        let total = sets.values.reduce(0, +)
        guard total > 0 else { return ([], [:]) }
        var regions: [BodyRegion: Double] = [:]
        for (muscle, value) in sets {
            regions[muscle.region, default: 0] += value / total
        }
        let top = sets.sorted { lhs, rhs in lhs.value == rhs.value ? lhs.key.rawValue < rhs.key.rawValue : lhs.value > rhs.value }
            .prefix(5)
            .map { YearInReview.MuscleHighlight(muscle: $0.key, sets: $0.value, share: $0.value / total) }
        return (Array(top), regions)
    }
}

/// Ein Kalendermonat für das Monats-Wrapped.
public struct ReviewMonth: Hashable, Comparable, Identifiable, Sendable {
    public var year: Int
    /// 1–12
    public var month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public var id: Int {
        year * 100 + month
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.id < rhs.id
    }

    /// Der Monat vor `date`.
    public static func previous(to date: Date, calendar: Calendar) -> ReviewMonth {
        let previous = calendar.date(byAdding: .month, value: -1, to: date) ?? date
        return ReviewMonth(year: calendar.component(.year, from: previous), month: calendar.component(.month, from: previous))
    }
}

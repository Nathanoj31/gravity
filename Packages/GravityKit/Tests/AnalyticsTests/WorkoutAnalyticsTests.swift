import Analytics
import Domain
import Foundation
import InsightsEngine
import Persistence
import ProgressionEngine
import StrengthEngine
import SwiftData
import Testing

@MainActor
struct WorkoutAnalyticsTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let bench: Exercise
    /// Montag, 6. Januar 2025, 18 Uhr UTC.
    private let monday = Date(timeIntervalSince1970: 1_736_186_400)

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        context = container.mainContext
        bench = Exercise(name: "Bankdrücken", kind: .weightReps, equipment: .barbell)
        context.insert(bench)
        bench.muscleTargets = [
            MuscleTarget(muscle: .chest, role: .primary),
            MuscleTarget(muscle: .triceps, role: .secondary),
        ]
    }

    @discardableResult
    private func workout(dayOffset: Double, sets: [(Double, Int)], variant: ExerciseVariant? = nil) throws -> Workout {
        let start = monday.addingTimeInterval(dayOffset * 86_400)
        let workout = Workout(startedAt: start)
        workout.endedAt = start.addingTimeInterval(3_600)
        context.insert(workout)
        let entry = WorkoutExercise(order: 0)
        context.insert(entry)
        entry.exercise = bench
        entry.variant = variant
        workout.exercises = [entry]
        entry.sets = sets.enumerated().map { index, values in
            let set = SetEntry(order: index)
            set.weight = values.0
            set.reps = values.1
            set.rir = 2
            set.completedAt = start.addingTimeInterval(Double(index) * 120)
            return set
        }
        try context.save()
        return workout
    }

    @Test func digestsCountVolumeMusclesAndRecords() throws {
        try workout(dayOffset: 0, sets: [(80, 8), (80, 8)])
        let second = try workout(dayOffset: 2, sets: [(85, 8)])

        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))
        #expect(analytics.digests.count == 2)
        let first = try #require(analytics.digests.first)
        #expect(first.volume == 1_280)
        #expect(first.setsPerMuscle[.chest] == 2)
        #expect(first.setsPerMuscle[.triceps] == 1)
        #expect(first.personalRecords == 0)
        let latest = try #require(analytics.digest(for: second.id))
        #expect(latest.personalRecords > 0)
    }

    @Test func weeklyValuesAndStreaks() throws {
        try workout(dayOffset: -7, sets: [(80, 8)])
        try workout(dayOffset: -5, sets: [(80, 8)])
        try workout(dayOffset: 0, sets: [(80, 8)])
        try workout(dayOffset: 1, sets: [(80, 8)])
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))
        let now = monday.addingTimeInterval(2 * 86_400)

        let volumes = analytics.weeklyVolumes(weeks: 3, now: now)
        #expect(volumes == [0, 1_280, 1_280])
        let streak = analytics.streaks(weeklyTarget: 2, now: now)
        #expect(streak.current == 2)
        #expect(analytics.digests(in: analytics.week(containing: now)).count == 2)
    }

    @Test func calendarAndStreakIgnoreWalksFromHealth() throws {
        try workout(dayOffset: 0, sets: [(80, 8)])
        let walk = Workout(startedAt: monday.addingTimeInterval(86_400), source: .imported)
        walk.title = "Gehen"
        walk.endedAt = walk.startedAt.addingTimeInterval(1_800)
        context.insert(walk)
        let strength = Workout(startedAt: monday.addingTimeInterval(2 * 86_400), source: .imported)
        strength.title = GymActivity.strengthTraining
        strength.endedAt = strength.startedAt.addingTimeInterval(3_600)
        context.insert(strength)
        try context.save()

        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))
        #expect(analytics.digests.count == 2)
        #expect(analytics.allWorkouts.count == 3)
        #expect(analytics.heatmap.values.reduce(0, +) == 2)
        #expect(analytics.trainingDays[analytics.calendar.startOfDay(for: walk.startedAt)] == nil)
        #expect(analytics.trainingDays[analytics.calendar.startOfDay(for: strength.startedAt)]?.sessions == 1)
    }

    /// Jonathans Fall aus KW 49: viele kurz gestartete, leere Trainings an zwei Tagen.
    /// Home, Kachel und Kalender müssen dieselben Zahlen zeigen.
    @Test func emptySessionsAndSameDayTrainingsCountConsistently() throws {
        try workout(dayOffset: 3, sets: [(80, 8)])
        try workout(dayOffset: 3, sets: [(60, 10)])
        try workout(dayOffset: 4, sets: [(85, 6)])
        for offset in [3.0, 3.0, 4.0, 4.0, 4.0] {
            let empty = Workout(startedAt: monday.addingTimeInterval(offset * 86_400 + 600))
            empty.endedAt = empty.startedAt.addingTimeInterval(5)
            context.insert(empty)
        }
        let walk = Workout(startedAt: monday.addingTimeInterval(86_400), source: .imported)
        walk.title = "Gehen"
        walk.endedAt = walk.startedAt.addingTimeInterval(1_800)
        context.insert(walk)
        try context.save()

        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))
        let now = monday.addingTimeInterval(5 * 86_400)
        let goal = analytics.weeklyGoal(target: 3, now: now)
        #expect(goal.sessions == 3)
        #expect(goal.days == 2)
        #expect(!goal.isReached)
        #expect(goal.remaining == 1)

        let week = analytics.stats(in: analytics.week(containing: now))
        #expect(week.workouts == 3)
        #expect(week.trainingDays == 2)
        #expect(analytics.streaks(weeklyTarget: 3, now: now).thisWeek == 2)
        #expect(analytics.trainingDays.count == 2)
        #expect(analytics.trainingDays.values.map(\.sessions).reduce(0, +) == 3)
        #expect(analytics.allWorkouts.count == 9)
    }

    @Test func emptySessionIsDetected() throws {
        let filled = try workout(dayOffset: 0, sets: [(80, 8)])
        let empty = Workout(startedAt: monday)
        empty.endedAt = monday.addingTimeInterval(10)
        context.insert(empty)
        let imported = Workout(startedAt: monday, source: .imported)
        imported.title = GymActivity.strengthTraining
        context.insert(imported)

        #expect(!filled.isEmptySession && filled.countsAsTraining)
        #expect(empty.isEmptySession && !empty.countsAsTraining)
        #expect(!imported.isEmptySession && imported.countsAsTraining)
    }

    @Test func sessionScoreIsInRange() throws {
        let first = try workout(dayOffset: 0, sets: [(80, 8)])
        let second = try workout(dayOffset: 2, sets: [(80, 10), (80, 10)])
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))
        #expect(analytics.digest(for: first.id)?.exerciseProgress == [.new])
        #expect(analytics.digest(for: second.id)?.exerciseProgress == [.better])
        let score = try #require(analytics.sessionScore(for: second.id, weeklyTarget: 3))
        #expect((0...100).contains(score))
        #expect(analytics.sessionScore(for: UUID(), weeklyTarget: 3) == nil)
    }

    @Test func shortSessionHasNoScore() throws {
        try workout(dayOffset: 0, sets: [(80, 8)])
        let short = try workout(dayOffset: 2, sets: [(85, 8)])
        short.endedAt = short.startedAt.addingTimeInterval(120)
        try context.save()
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))
        #expect(try #require(analytics.digest(for: short.id)).isShortSession)
        #expect(analytics.sessionScore(for: short.id, weeklyTarget: 3) == nil)
    }

    @Test func plannedDeloadWeekTriggersHint() throws {
        let plans = SwiftDataPlanRepository(context: context)
        let plan = try plans.createPlan(name: "PPL", dayNames: ["Push"])
        try plans.startMesocycle(for: plan, weeks: 2, weeklyIncreasePercent: nil, deloadLastWeek: true, start: monday)
        let analytics = WorkoutAnalytics(workouts: [])
        #expect(analytics.deloadReasons(plans: [plan], now: monday.addingTimeInterval(86_400)).isEmpty)
        let reasons = analytics.deloadReasons(plans: [plan], now: monday.addingTimeInterval(8 * 86_400))
        #expect(reasons.contains(.plannedDeloadWeek))
    }

    @Test func yearInReviewSummarizesTheYear() throws {
        try workout(dayOffset: 0, sets: [(80, 8), (80, 8)])
        try workout(dayOffset: 2, sets: [(85, 8)])
        try workout(dayOffset: 7, sets: [(90, 5)])
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))

        #expect(analytics.reviewYears == [2025])
        let review = try #require(analytics.yearInReview(2025, weeklyTarget: 1))
        #expect(review.workouts == 3)
        #expect(review.workingSets == 4)
        #expect(review.volume == 1_280 + 680 + 450)
        #expect(abs(review.hours - 3) < 0.001)
        #expect(review.longestStreakWeeks == 2)
        #expect(review.topExercises.first?.name == "Bankdrücken")
        #expect(review.topExercises.first?.sessions == 3)
        #expect(review.topExercises.first?.bestOneRepMax != nil)
        #expect(review.favoriteWeekday == 1)
        #expect(review.busiestMonth == 1)
        #expect(review.trainingDays == 3)
        #expect(review.monthlyWorkouts.first == 3)
        #expect(review.weekdayWorkouts.reduce(0, +) == 3)
        #expect(review.heaviestLift?.weight == 90)
        #expect(review.strongestProgress?.exercise == "Bankdrücken")
        #expect(review.previousYearWorkouts == nil)
        #expect(review.longestSession != nil)
        #expect(analytics.yearInReview(2024, weeklyTarget: 1) == nil)
    }

    @Test func monthInReviewSummarizesTheMonth() throws {
        try workout(dayOffset: 0, sets: [(80, 8), (80, 8)])
        try workout(dayOffset: 2, sets: [(85, 8)])
        try workout(dayOffset: 30, sets: [(90, 5)])
        let analytics = WorkoutAnalytics(workouts: try context.fetch(GravityQueries.finishedWorkouts))

        #expect(analytics.reviewMonths == [ReviewMonth(year: 2025, month: 2), ReviewMonth(year: 2025, month: 1)])
        let january = try #require(analytics.monthInReview(ReviewMonth(year: 2025, month: 1), weeklyTarget: 1))
        #expect(january.month == 1)
        #expect(january.isMonth)
        #expect(january.workouts == 2)
        #expect(january.dayCount == 31)
        let february = try #require(analytics.monthInReview(ReviewMonth(year: 2025, month: 2), weeklyTarget: 1))
        #expect(february.workouts == 1)
        #expect(february.previousYearWorkouts == 2)
        #expect(analytics.monthInReview(ReviewMonth(year: 2025, month: 3), weeklyTarget: 1) == nil)
    }

    @Test func relativeStrengthDividesByBodyWeight() throws {
        try workout(dayOffset: 0, sets: [(80, 8)])
        try workout(dayOffset: 7, sets: [(90, 8)])
        let weights = [DatedValue(date: monday.addingTimeInterval(-86_400), value: 80)]

        let report = ExerciseHistory(exercise: bench).relativeStrength(
            exerciseName: bench.name,
            bodyWeights: weights,
            now: monday.addingTimeInterval(8 * 86_400)
        )
        #expect(report.series.count == 2)
        #expect(abs((report.latest ?? 0) - 90 * (1 + 8.0 / 30) / 80) < 0.001)
        #expect((report.change ?? 0) > 0)
        #expect(report.lift == .benchPress)
        // 1RM 114 kg bei 80 kg = 1,43 × KG: Fortgeschritten (ab 1,0 ×), Stark ab 1,5 ×.
        #expect(report.rating?.level == .intermediate)
    }

    @Test func bodyweightRepsCountForStrengthLevel() {
        // 15 Klimmzüge ohne Zusatz und ohne Körpergewicht am Satz: Messwert vom Tag (63 kg) gilt,
        // und die hohe Wdh.-Zahl fließt ein (früher ab 13 Wdh. ignoriert).
        let session = ExerciseSession(date: monday, sets: [
            LoggedSet(kind: .bodyweight, values: SetValues(reps: 15)),
            LoggedSet(kind: .weightedBodyweight, values: SetValues(reps: 5, addedWeight: 10), bodyweight: 63),
        ])
        let best = ExerciseHistory.bestOneRepMax(in: session, fallbackBodyWeight: 63)
        #expect(abs((best ?? 0) - 63 * 1.5) < 0.001)
        #expect(ExerciseHistory.bestBodyweightReps(in: session) == 15)
        #expect(ExerciseHistory.bestOneRepMax(in: session, fallbackBodyWeight: nil).map { abs($0 - 73 * (1 + 5.0 / 30)) < 0.001 } == true)
    }

    @Test func exerciseHistoryNormalizesVariants() throws {
        let machine = ExerciseVariant(name: "Maschine")
        context.insert(machine)
        machine.exercise = bench
        machine.conversionFactor = 0.5
        try workout(dayOffset: 0, sets: [(100, 5)])
        try workout(dayOffset: 2, sets: [(200, 5)], variant: machine)

        let history = ExerciseHistory(exercise: bench)
        #expect(history.sessions.count == 2)
        let volumes = history.volumeSeries.map { $0.value }
        #expect(volumes == [500, 500])
        #expect(history.records.heaviestWeight == 100)
        #expect(history.oneRepMaxSeries.count == 2)
        #expect(history.recentEntries(limit: 1).count == 1)
    }

    @Test func lastSessionsNameTheLatestWorkoutPerMuscle() throws {
        try workout(dayOffset: 0, sets: [(80, 8), (80, 8)])
        let latest = try workout(dayOffset: 2, sets: [(85, 8), (85, 6), (85, 5)])
        latest.title = "Push"
        try context.save()

        let sessions = MuscleStatus.lastSessions(from: try context.fetch(GravityQueries.finishedWorkouts))
        let chest = try #require(sessions[.chest])
        #expect(chest.workoutID == latest.id)
        #expect(chest.workoutTitle == "Push")
        #expect(chest.exercises == [.init(name: "Bankdrücken", sets: 3, role: .primary)])
        #expect(chest.exerciseSummary == "Bankdrücken")
        #expect(chest.date == latest.startedAt.addingTimeInterval(240))
        #expect(sessions[.triceps]?.exercises.first?.role == .secondary)
        #expect(sessions[.quads] == nil)
    }
}

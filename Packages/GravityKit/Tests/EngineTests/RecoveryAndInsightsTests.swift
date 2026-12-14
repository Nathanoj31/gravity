import Domain
import Foundation
import InsightsEngine
import RecoveryEngine
import StrengthEngine
import Testing

struct RecoveryEngineTests {
    private let workout = Date(timeIntervalSince1970: 1_764_756_000)
    private let model = RecoveryModel()

    private func sets(_ count: Int, _ muscle: MuscleGroup, role: MuscleRole = .primary, rir: Int? = 2) -> [MuscleStimulus] {
        (0..<count).map { index in
            MuscleStimulus(date: workout.addingTimeInterval(Double(index) * 120), muscle: muscle, role: role, rir: rir)
        }
    }

    @Test func intensityFollowsRIR() {
        #expect(model.intensity(rir: 0) == 1.2)
        #expect(model.intensity(rir: 2) == 1.0)
        #expect(model.intensity(rir: 4) == 0.7)
        #expect(model.intensity(rir: nil) == 1.0)
    }

    @Test func recoversLinearlyOverMuscleSpecificTime() throws {
        let stimuli = sets(6, .biceps)
        let end = try #require(stimuli.last?.date)
        let right = try #require(model.status(stimuli: stimuli, now: end)[.biceps])
        #expect(right.percent == 0)
        let half = try #require(model.status(stimuli: stimuli, now: end.addingTimeInterval(24 * 3_600))[.biceps])
        #expect(abs(half.percent - 50) < 0.001)
        #expect(half.segments == 5)
        #expect(model.status(stimuli: stimuli, now: end.addingTimeInterval(49 * 3_600))[.biceps] == .recovered)
        #expect(model.status(stimuli: stimuli, now: end)[.quads] == .recovered)
    }

    @Test func largeMusclesAndMoreSetsTakeLonger() {
        #expect(model.recoveryHours(for: .quads, load: 6) == 72)
        #expect(model.recoveryHours(for: .biceps, load: 6) == 48)
        #expect(abs(model.recoveryHours(for: .biceps, load: 11) - 48 * 1.4) < 1e-9)
        #expect(abs(model.recoveryHours(for: .biceps, load: 100) - 48 * 1.75) < 1e-9)
    }

    @Test func secondaryMusclesAreLessFatigued() throws {
        let stimuli = sets(6, .chest) + sets(6, .triceps, role: .secondary)
        let status = model.status(stimuli: stimuli, now: workout.addingTimeInterval(3_600))
        let triceps = try #require(status[.triceps])
        let chest = try #require(status[.chest])
        #expect(triceps.percent > chest.percent)
    }
}

struct InsightsEngineTests {
    private let calendar = Calendar.gravity
    /// Montag, 1. Dezember 2025, 18 Uhr (UTC).
    private let monday = Date(timeIntervalSince1970: 1_764_612_000)

    private func day(_ offset: Int, hour: Double = 0) -> Date {
        monday.addingTimeInterval(Double(offset) * 86_400 + hour * 3_600)
    }

    @Test func streakCountsWeeksReachingTheTarget() {
        let calculator = StreakCalculator(weeklyTarget: 2, calendar: calendar)
        // Drei Wochen mit Ziel, eine Lücke, dann zwei Wochen mit Ziel; laufende Woche erst ein Training.
        let weeks = [-42, -35, -28, -14, -7]
        let dates = weeks.flatMap { [day($0), day($0 + 2)] } + [day(1)]
        let result = calculator.streaks(for: dates, now: day(2))
        #expect(result.current == 2)
        #expect(result.longest == 3)
        #expect(result.thisWeek == 1)

        let reached = calculator.streaks(for: dates + [day(2)], now: day(3))
        #expect(reached.current == 3)
    }

    @Test func streakCountsTrainingDaysNotSessions() {
        let calculator = StreakCalculator(weeklyTarget: 3, calendar: calendar)
        // Vier Trainings an zwei Tagen erreichen ein Ziel von drei Trainingstagen nicht.
        // `day` liegt um 18 Uhr; −8 h und +2 h bleiben am selben Tag.
        let dates = [day(0, hour: -8), day(0, hour: 2), day(1, hour: -8), day(1, hour: 2)]
        let result = calculator.streaks(for: dates, now: day(2, hour: -9))
        #expect(result.thisWeek == 2)
        #expect(result.current == 0)
        #expect(calculator.streaks(for: dates + [day(2, hour: -8)], now: day(3)).current == 1)
    }

    @Test func weeklyGoalReportsSurplusAndRemaining() {
        let open = WeeklyGoalProgress(days: 2, sessions: 4, target: 3)
        #expect(!open.isReached && open.remaining == 1 && open.surplus == 0)
        #expect(open.fraction < 1)
        let exceeded = WeeklyGoalProgress(days: 4, sessions: 4, target: 3)
        #expect(exceeded.isReached && exceeded.surplus == 1 && exceeded.fraction == 1)
    }

    @Test func periodStatsCountTrainingDays() {
        let digests = [
            WorkoutDigest(startedAt: day(0, hour: -8), duration: 1_800, volume: 1_000, workingSets: 3),
            WorkoutDigest(startedAt: day(0, hour: 2), duration: 1_800, volume: 1_000, workingSets: 3),
            WorkoutDigest(startedAt: day(2), duration: 3_600, volume: 2_000, workingSets: 6),
        ]
        let stats = PeriodStats(digests, calendar: calendar)
        #expect(stats.workouts == 3)
        #expect(stats.trainingDays == 2)
    }

    @Test func weeklyReviewComparesWithPreviousWeek() throws {
        let digests = [
            WorkoutDigest(startedAt: day(0), duration: 3_600, volume: 10_000, workingSets: 20, setsPerMuscle: [.chest: 8]),
            WorkoutDigest(startedAt: day(2), duration: 1_800, volume: 5_000, workingSets: 10, setsPerMuscle: [.chest: 2, .lats: 6]),
            WorkoutDigest(startedAt: day(-5), duration: 3_600, volume: 12_000, workingSets: 24),
        ]
        let review = WeeklyReview(digests: digests, weekContaining: day(4), calendar: calendar)
        #expect(review.stats.workouts == 2)
        #expect(review.stats.volume == 15_000)
        #expect(review.stats.setsPerMuscle[.chest] == 10)
        #expect(review.comparison.workoutDifference == 1)
        #expect(try #require(review.comparison.volumeChange) == 0.25)
        #expect(Comparison.change(5, from: 0) == nil)
    }

    @Test func trainingTimeDistribution() {
        let digests = [day(0), day(7), day(3)].map { WorkoutDigest(startedAt: $0, duration: 0, volume: 0, workingSets: 0) }
        var utc = calendar
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        let distribution = TrainingTimeDistribution(digests: digests, calendar: utc)
        #expect(distribution.byWeekday == [1: 2, 4: 1])
        #expect(distribution.favoriteHour == 18)
    }

    @Test func sessionScoreWeightsAndRedistributes() {
        let score = SessionScore()
        let full = SessionScore.Input(
            exerciseProgress: [.better, .better],
            plannedSets: 20,
            completedPlannedSets: 20,
            trainingDaysThisWeek: 3,
            dayOfWeek: 5,
            weeklyTarget: 3
        )
        #expect(score.score(full) == 100)

        // Freies Training ohne Plan: Fortschritt (0,5) und Konstanz (0,15) teilen sich das Gewicht.
        let free = SessionScore.Input(exerciseProgress: [.better, .worse], trainingDaysThisWeek: 1, dayOfWeek: 7, weeklyTarget: 3)
        let expected = (0.5 * 0.8 + 0.15 / 3) / 0.65
        #expect(score.score(free) == Int((expected * 100).rounded()))
    }

    @Test func firstWorkoutIsNotPunished() {
        // Erstes Training überhaupt, montags, alle Plan-Sätze geschafft: früher 47, jetzt 90.
        let input = SessionScore.Input(
            exerciseProgress: [.new, .new, .new, .new],
            plannedSets: 14,
            completedPlannedSets: 14,
            trainingDaysThisWeek: 1,
            dayOfWeek: 1,
            weeklyTarget: 3
        )
        #expect(SessionScore().score(input) == 90)
    }

    @Test func consistencyFollowsTheWeekday() {
        let score = SessionScore()
        let monday = SessionScore.Input(trainingDaysThisWeek: 1, dayOfWeek: 1, weeklyTarget: 3)
        #expect(score.score(monday) == 100)
        let lateStart = SessionScore.Input(trainingDaysThisWeek: 1, dayOfWeek: 7, weeklyTarget: 3)
        #expect(score.score(lateStart) == 33)
    }
}

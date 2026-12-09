import Domain
import Foundation
import InsightsEngine
import StrengthEngine
import Testing

struct GoalForecastTests {
    private let start = Date(timeIntervalSince1970: 1_764_756_000)

    private func date(_ day: Double) -> Date {
        start.addingTimeInterval(day * 86_400)
    }

    private func point(_ day: Double, _ value: Double) -> GoalPoint {
        GoalPoint(date: date(day), value: value)
    }

    // MARK: Prognose

    @Test func steadyProgressProjectsTheDate() throws {
        // +1 kg pro Woche von 80 kg: 100 kg nach 20 Wochen ab Tag 0, also 140 Tage.
        let points = (0...6).map { point(Double($0) * 7, 80 + Double($0)) }
        let forecast = GoalForecaster().forecast(points: points, target: 100, achievedAt: nil, now: date(42))
        guard case .expected(let eta, let gain) = forecast else {
            Issue.record("Erwartet eine Prognose, bekam \(forecast)")
            return
        }
        #expect(abs(gain - 1) < 0.0001)
        #expect(abs(eta.timeIntervalSince(date(140))) < 86_400)
    }

    @Test func oneOutlierBarelyMovesTheTrend() throws {
        var points = (0...6).map { point(Double($0) * 7, 80 + Double($0)) }
        points[3].value = 95
        let forecast = GoalForecaster().forecast(points: points, target: 100, achievedAt: nil, now: date(42))
        guard case .expected(_, let gain) = forecast else {
            Issue.record("Erwartet eine Prognose, bekam \(forecast)")
            return
        }
        #expect(abs(gain - 1) < 0.2)
    }

    @Test func flatOrFallingIsStalled() {
        let flat = (0...5).map { point(Double($0) * 7, 80) }
        #expect(GoalForecaster().forecast(points: flat, target: 100, achievedAt: nil, now: date(35)) == .stalled)
        let falling = (0...5).map { point(Double($0) * 7, 80 - Double($0)) }
        #expect(GoalForecaster().forecast(points: falling, target: 100, achievedAt: nil, now: date(35)) == .stalled)
    }

    @Test func needsEnoughSessionsOverEnoughTime() {
        let forecaster = GoalForecaster()
        #expect(forecaster.forecast(points: [], target: 10, achievedAt: nil, now: start) == .needsData(sessionsNeeded: 3))
        #expect(forecaster.forecast(points: [point(0, 5), point(7, 6)], target: 10, achievedAt: nil, now: date(7)) == .needsData(sessionsNeeded: 1))
        // Drei Trainings in drei Tagen reichen nicht für ein Tempo.
        let crowded = [point(0, 5), point(1, 6), point(2, 7)]
        #expect(forecaster.forecast(points: crowded, target: 10, achievedAt: nil, now: date(2)) == .needsData(sessionsNeeded: 1))
        // Alte Trainings außerhalb des Zeitraums zählen nicht.
        let old = [point(0, 5), point(14, 6), point(28, 7)]
        #expect(forecaster.forecast(points: old, target: 10, achievedAt: nil, now: date(400)) == .needsData(sessionsNeeded: 3))
    }

    @Test func slowProgressEndsAtTheHorizon() {
        let points = (0...5).map { point(Double($0) * 7, 50 + Double($0) * 0.2) }
        let forecast = GoalForecaster().forecast(points: points, target: 100, achievedAt: nil, now: date(35))
        guard case .beyondHorizon = forecast else {
            Issue.record("Erwartet „über 2 Jahre“, bekam \(forecast)")
            return
        }
    }

    @Test func reachedWins() {
        #expect(GoalForecaster().forecast(points: [], target: 10, achievedAt: start, now: date(3)) == .reached(start))
    }

    // MARK: Werte je Training

    private func session(_ sets: [LoggedSet]) -> ExerciseSession {
        ExerciseSession(date: start, sets: sets)
    }

    @Test func loadGoalsUseEpleyButNeedARealSetToBeReached() throws {
        let measure = GoalMeasure()
        let session = session([LoggedSet(kind: .weightReps, values: SetValues(weight: 90, reps: 5))])
        let value = try #require(measure.value(in: session, metric: .load(reps: 1)))
        #expect(abs(value - 105) < 0.0001)
        #expect(!measure.isAchieved(in: session, metric: .load(reps: 1), target: 100))
        #expect(measure.isAchieved(in: session, metric: .load(reps: 5), target: 90))
        #expect(measure.value(in: session, metric: .load(reps: 5)) == 90)
    }

    @Test func weightedBodyweightGoalsCountTheAddedWeight() throws {
        let measure = GoalMeasure()
        let set = LoggedSet(kind: .weightedBodyweight, values: SetValues(reps: 1, addedWeight: 40), bodyweight: 80)
        #expect(measure.value(in: session([set]), metric: .load(reps: 1)) == 40)
        // 5 × +20 kg bei 80 kg KG: 100 × (1 + 5/30) = 116,7 gesamt → +36,7 kg für 1 Wdh.
        let fives = LoggedSet(kind: .weightedBodyweight, values: SetValues(reps: 5, addedWeight: 20), bodyweight: 80)
        let estimate = try #require(measure.value(in: session([fives]), metric: .load(reps: 1)))
        #expect(abs(estimate - (100 * (1 + 5.0 / 30) - 80)) < 0.0001)
        #expect(measure.value(in: session([fives]), metric: .reps) == 5)
    }

    @Test func repsAndHoldsIgnoreBandsKippingAndWarmups() {
        let measure = GoalMeasure()
        var kipping = LoggedSet(kind: .bodyweight, values: SetValues(reps: 20))
        kipping.technique.quality = .kipping
        var banded = LoggedSet(kind: .bodyweight, values: SetValues(reps: 18, assistWeight: 15))
        banded.technique.band = .red
        let warmup = LoggedSet(kind: .bodyweight, type: .warmup, values: SetValues(reps: 25))
        let clean = LoggedSet(kind: .bodyweight, values: SetValues(reps: 12))
        #expect(measure.value(in: session([kipping, banded, warmup, clean]), metric: .reps) == 12)

        let hold = LoggedSet(kind: .duration, values: SetValues(durationSeconds: 8))
        #expect(measure.value(in: session([hold]), metric: .hold) == 8)
        #expect(measure.isAchieved(in: session([hold]), metric: .hold, target: 8))
        #expect(!measure.isAchieved(in: session([hold]), metric: .hold, target: 10))
    }
}

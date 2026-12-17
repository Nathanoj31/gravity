import Domain
import Foundation
import InsightsEngine
import StrengthEngine
import Testing

struct StrengthLevelTests {
    @Test func liftIsRecognizedByName() {
        #expect(StrengthLift.matching(name: "Bankdrücken") == .benchPress)
        #expect(StrengthLift.matching(name: "Klimmzüge") == .pullUp)
        #expect(StrengthLift.matching(name: " Kniebeugen ") == .squat)
        #expect(StrengthLift.matching(name: "Seitheben") == nil)
    }

    @Test func benchPressIsRatedByBodyWeight() throws {
        // 102 kg bei 63 kg = 1,62 × KG: Stark beginnt bei 1,5 ×, Elite bei 2,0 ×.
        let rating = try #require(StrengthLift.benchPress.rating(oneRepMax: 102, bodyWeight: 63))
        #expect(rating.level == .strong)
        #expect(rating.nextLevel == .elite)
        #expect(abs((rating.toNextLevel ?? 0) - 24) < 0.01)
        #expect(rating.position > 3 && rating.position < 4)
    }

    @Test func extremesStayOnTheScale() throws {
        let weak = try #require(StrengthLift.squat.rating(oneRepMax: 20, bodyWeight: 80))
        #expect(weak.level == .newcomer)
        #expect(weak.position >= 0)
        let elite = try #require(StrengthLift.deadlift.rating(oneRepMax: 400, bodyWeight: 80))
        #expect(elite.level == .elite)
        #expect(elite.toNextLevel == nil)
        #expect(elite.position < 5)
        #expect(StrengthLift.dip.rating(oneRepMax: 100, bodyWeight: 0) == nil)
    }

    @Test func pullUpLevelsInRepsWithoutWeight() {
        // Epley mit Gesamtlast = KG: Fortgeschritten ab 1,3 × → 9 Wdh., Stark ab 1,55 × → 17 Wdh.
        #expect(StrengthLift.pullUp.repsAtBodyweight(for: .intermediate, bodyWeight: 63) == 9)
        #expect(StrengthLift.pullUp.repsAtBodyweight(for: .strong, bodyWeight: 63) == 17)
        #expect(StrengthLift.pullUp.repsAtBodyweight(for: .elite, bodyWeight: 63) == 26)
        #expect(StrengthLift.pullUp.repsAtBodyweight(for: .elite, bodyWeight: 63, maxReps: 20) == nil)
        #expect(StrengthLift.pullUp.repsAtBodyweight(for: .newcomer, bodyWeight: 63) == nil)
    }
}

struct ReadinessTests {
    private let now = Date(timeIntervalSince1970: 1_765_600_000)

    private func night(hours: Double, endingHoursAgo: Double = 3) -> SleepNight {
        let end = now.addingTimeInterval(-endingHoursAgo * 3_600)
        return SleepNight(start: end.addingTimeInterval(-hours * 3_600 - 1_800), end: end, asleep: hours * 3_600)
    }

    private func restingHeartRate(baseline: Double, today: Double) -> [HealthReading] {
        (1...20).map { HealthReading(date: now.addingTimeInterval(-Double($0) * 86_400), value: baseline) }
            + [HealthReading(date: now.addingTimeInterval(-3_600), value: today)]
    }

    private func trainings(lastWeekSets: Int, earlierWeeklySets: Int) -> [WorkoutDigest] {
        let recent = WorkoutDigest(startedAt: now.addingTimeInterval(-2 * 86_400), duration: 3_600, volume: 1, workingSets: lastWeekSets)
        let earlier = (0..<4).map { week in
            WorkoutDigest(
                startedAt: now.addingTimeInterval(-Double(10 + week * 7) * 86_400),
                duration: 3_600,
                volume: 1,
                workingSets: earlierWeeklySets
            )
        }
        return [recent] + earlier
    }

    @Test func wellRestedIsGood() throws {
        let readiness = try #require(Readiness(
            sleep: [night(hours: 8)],
            restingHeartRate: restingHeartRate(baseline: 54, today: 52),
            trainings: trainings(lastWeekSets: 40, earlierWeeklySets: 40),
            now: now
        ))
        #expect(readiness.score == 100)
        #expect(readiness.rating == .good)
        #expect(readiness.part(.restingHeartRate)?.change == -2)
    }

    @Test func shortSleepHighPulseAndHeavyWeekLowerTheScore() throws {
        let readiness = try #require(Readiness(
            sleep: [night(hours: 5)],
            restingHeartRate: restingHeartRate(baseline: 52, today: 58),
            trainings: trainings(lastWeekSets: 80, earlierWeeklySets: 40),
            now: now
        ))
        #expect(readiness.score < 50)
        #expect(readiness.rating == .low)
        #expect(readiness.part(.load)?.rating == .low)
    }

    @Test func heartRateVariabilityAboveBaselineIsGoodAndBelowIsLow() throws {
        let high = try #require(Readiness(
            sleep: [],
            restingHeartRate: [],
            heartRateVariability: restingHeartRate(baseline: 50, today: 55),
            trainings: [],
            now: now
        ))
        #expect(high.score == 100)
        #expect(abs((high.part(.heartRateVariability)?.change ?? 0) - 0.1) < 0.001)

        let low = try #require(Readiness(
            sleep: [],
            restingHeartRate: [],
            heartRateVariability: restingHeartRate(baseline: 50, today: 40),
            trainings: [],
            now: now
        ))
        #expect(low.score == 0)
        #expect(low.rating == .low)
    }

    @Test func heartRateVariabilityNeedsBaseline() {
        let readings = [HealthReading(date: now.addingTimeInterval(-3_600), value: 60)]
        #expect(Readiness(sleep: [], restingHeartRate: [], heartRateVariability: readings, trainings: [], now: now) == nil)
    }

    @Test func missingFactorsAreLeftOut() throws {
        let readiness = try #require(Readiness(sleep: [night(hours: 6)], restingHeartRate: [], trainings: [], now: now))
        let factors = readiness.parts.map { $0.factor }
        #expect(factors == [.sleep])
        #expect(readiness.score == 50)
        // Alte Nacht zählt nicht mehr.
        #expect(Readiness(sleep: [night(hours: 8, endingHoursAgo: 30)], restingHeartRate: [], trainings: [], now: now) == nil)
    }
}

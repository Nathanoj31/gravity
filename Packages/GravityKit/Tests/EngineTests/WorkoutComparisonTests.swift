import Foundation
import InsightsEngine
import Testing

struct WorkoutComparisonTests {
    private let push = UUID()
    private let legs = UUID()

    private func digest(day: Int, planDay: UUID?) -> WorkoutDigest {
        WorkoutDigest(
            startedAt: Date(timeIntervalSince1970: TimeInterval(day) * 86_400),
            duration: 3_600,
            volume: 1_000,
            workingSets: 10,
            planDayID: planDay
        )
    }

    @Test func prefersSamePlanDay() {
        let older = digest(day: 1, planDay: push)
        let between = digest(day: 3, planDay: legs)
        let current = digest(day: 5, planDay: push)
        #expect(current.previousComparable(in: [current, between, older])?.id == older.id)
    }

    @Test func fallsBackToLastWorkout() {
        let older = digest(day: 1, planDay: nil)
        let latest = digest(day: 3, planDay: legs)
        let current = digest(day: 5, planDay: nil)
        #expect(current.previousComparable(in: [older, latest, current])?.id == latest.id)
    }

    @Test func firstWorkoutHasNothingToCompare() {
        let current = digest(day: 5, planDay: push)
        let later = digest(day: 7, planDay: push)
        #expect(current.previousComparable(in: [current, later]) == nil)
    }
}

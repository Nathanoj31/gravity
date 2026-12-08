import Domain
import Foundation
import Persistence

/// Zusammenfassung nach dem Training (WO-20). Bestleistungen und Session-Score folgen mit M2 und M5.
public struct WorkoutSummary: Hashable, Sendable {
    public let workoutID: UUID
    public let title: String
    public let startedAt: Date
    public let duration: TimeInterval
    public let exerciseCount: Int
    public let totals: WorkoutTotals
    /// Spindnummer zur Erinnerung beim Beenden (WO-02).
    public let lockerNumber: String?
    /// Echte Pausen aus den Haken-Zeitpunkten.
    public let rest: RestStatistics?

    @MainActor
    public init(workout: Workout) {
        workoutID = workout.id
        title = workout.displayTitle
        startedAt = workout.startedAt
        duration = workout.duration()
        exerciseCount = workout.orderedExercises.count { !$0.loggedSets.isEmpty }
        totals = workout.totals
        lockerNumber = workout.lockerNumber
        rest = workout.restStatistics
    }
}

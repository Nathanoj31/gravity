import Domain
import Foundation
import GymOccupancyService
import Persistence

/// Welche der nächsten Trainingstage kürzere Öffnungszeiten haben (Ideenliste 15.12.2026, Punkte 3 und 4).
///
/// Trainingstag = fester Wochentag im zuletzt genutzten Plan; ohne feste Wochentage zählen die Gym-Tage des
/// Wochenziels, ohne beides jeder Tag (dann lieber einmal zu oft Bescheid geben).
@MainActor
enum GymShortDays {
    static func upcoming(
        hours: GymOpeningHours,
        plans: [Plan],
        recentWorkouts: [Workout],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [GymShortDay] {
        let plan = plans
            .filter { !$0.isArchived && $0.hasFixedWeekdays }
            .max { ($0.lastUsedAt ?? $0.createdAt) < ($1.lastUsedAt ?? $1.createdAt) }
        let goal = WeeklyGoalPlan.load(now: now)
        let minutes = typicalMinutes(recentWorkouts)
        let today = calendar.startOfDay(for: now)
        return (0...8).compactMap { offset -> GymShortDay? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let special = hours.closesEarly(on: day, calendar: calendar) else { return nil }
            var name: String?
            if let plan {
                guard let planned = plan.scheduledDays(on: day, calendar: calendar).first else { return nil }
                name = planned.name
            } else if goal.gymTarget > 0 {
                // Wochenziel: 0 = Montag … 6 = Sonntag.
                let index = (calendar.component(.weekday, from: day) + 5) % 7
                guard goal.isPlanned(.gym, weekday: index) else { return nil }
            }
            return GymShortDay(
                day: day,
                closesAt: special.hours.isClosed ? nil : special.hours.closes,
                workoutName: name,
                typicalMinutes: minutes
            )
        }
    }

    /// Mittlere Dauer der letzten Gym-Trainings, sonst 75 Minuten.
    static func typicalMinutes(_ workouts: [Workout]) -> Int {
        let durations = workouts
            .filter(\.isGymSession)
            .compactMap { workout in workout.endedAt.map { Int($0.timeIntervalSince(workout.startedAt) / 60) } }
            .filter { $0 >= 20 && $0 <= 240 }
            .sorted()
        guard !durations.isEmpty else { return 75 }
        return durations[durations.count / 2]
    }
}

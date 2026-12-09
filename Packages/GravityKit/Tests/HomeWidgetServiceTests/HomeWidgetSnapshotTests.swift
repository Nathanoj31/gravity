import Foundation
import HomeWidgetService
import InsightsEngine
import Testing

struct HomeWidgetSnapshotTests {
    private let calendar = Calendar.gravity
    /// Montag, 1. Dezember 2025, 18 Uhr (MEZ).
    private let monday = Date(timeIntervalSince1970: 1_764_608_400)

    private func day(_ offset: Int, hour: Double = 0) -> Date {
        monday.addingTimeInterval(Double(offset) * 86_400 + hour * 3_600)
    }

    @Test func mergesTrainingsOnTheSameDay() {
        let snapshot = HomeWidgetSnapshot(
            workoutDates: [day(0), day(0, hour: 2), day(2)],
            weeklyTarget: 3,
            showsOccupancy: true,
            clubID: "1",
            calendar: calendar
        )
        #expect(snapshot.trainingDays.count == 2)
    }

    @Test func statusFollowsTheWeekAtRenderTime() {
        // Vorwoche: Ziel 2 erreicht (Tage −7, −5). Diese Woche: Montag und Mittwoch.
        let snapshot = HomeWidgetSnapshot(
            workoutDates: [day(-7), day(-5), day(0), day(2)],
            weeklyTarget: 2,
            showsOccupancy: false,
            clubID: "1",
            calendar: calendar
        )
        let wednesday = snapshot.status(now: day(2, hour: 3), calendar: calendar)
        #expect(wednesday.goal.days == 2)
        #expect(wednesday.goal.isReached)
        #expect(wednesday.streakWeeks == 2)
        #expect(wednesday.trainedWeekdays == [true, false, true, false, false, false, false])

        // Nächster Montag: neue Woche ohne Training, die Serie bleibt bis Sonntag bestehen.
        let nextMonday = snapshot.status(now: day(7, hour: 1), calendar: calendar)
        #expect(nextMonday.goal.days == 0)
        #expect(nextMonday.streakWeeks == 2)
        #expect(nextMonday.trainedWeekdays.allSatisfy { !$0 })
    }

    @Test func storeWithoutAppGroupIsUnavailable() {
        #expect(!HomeWidgetStore(groupID: nil).isAvailable)
        #expect(HomeWidgetStore(groupID: nil).load() == nil)
    }
}

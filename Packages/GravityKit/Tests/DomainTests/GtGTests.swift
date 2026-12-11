import Domain
import Foundation
import Testing

struct GtGTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func countsOnlySetsOfTheSameDay() {
        let sets = [(date: date(10, 13), reps: 5), (date: date(10, 10), reps: 4), (date: date(9, 19), reps: 5)]
        let progress = GtGProgress.on(date(10, 18), sets: sets, settings: GtGSettings(setsPerDay: 5, repsPerSet: 5), calendar: calendar)
        #expect(progress.done == 2)
        #expect(progress.totalReps == 9)
        #expect(progress.setTimes.first == date(10, 10))
        #expect(progress.lastSetTime == date(10, 13))
        #expect(progress.remaining == 3)
        #expect(!progress.isComplete)
    }

    @Test func completeAndFractionCapped() {
        let progress = GtGProgress(setTimes: (0..<6).map { date(10, 8 + $0) }, target: 5, totalReps: 30)
        #expect(progress.isComplete)
        #expect(progress.fraction == 1)
        #expect(progress.remaining == 0)
    }

    @Test func settingsAreAtLeastOne() {
        let settings = GtGSettings(setsPerDay: 0, repsPerSet: -2)
        #expect(settings.setsPerDay == 1)
        #expect(settings.repsPerSet == 1)
    }
}

struct GtGSettingsStorageTests {
    @Test func roundTripsThroughData() {
        let settings = GtGSettings(isEnabled: false, exerciseID: UUID(), exerciseName: "Dips", setsPerDay: 4, repsPerSet: 8)
        #expect(GtGSettings(data: settings.data) == settings)
    }

    @Test func liveActivityIsOffByDefaultAndForOlderData() throws {
        #expect(GtGSettings.standard.showsLiveActivity == false)
        let old = Data(#"{"isEnabled":true,"exerciseName":"Dips","setsPerDay":4,"repsPerSet":8}"#.utf8)
        let settings = GtGSettings(data: old)
        #expect(settings.exerciseName == "Dips")
        #expect(settings.showsLiveActivity == false)
        let enabled = GtGSettings(showsLiveActivity: true)
        #expect(GtGSettings(data: enabled.data).showsLiveActivity)
    }

    @Test func brokenDataFallsBackToStandard() {
        #expect(GtGSettings(data: Data("kaputt".utf8)) == .standard)
    }
}

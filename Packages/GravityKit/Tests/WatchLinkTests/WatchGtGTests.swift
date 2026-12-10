import Foundation
import Testing
import WatchLink

struct WatchGtGTests {
    @Test func gtgCommandsSurviveTheTrip() {
        let date = Date(timeIntervalSince1970: 1_765_000_000)
        for command in [WatchCommand.logGtGSet(date: date), .undoGtGSet(date: date)] {
            #expect(WatchLinkCoding.command(from: WatchLinkCoding.message(for: command)) == command)
        }
    }

    @Test func doneResetsOnTheNextDay() {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_765_000_000))
        let state = WatchGtGState(isEnabled: true, exerciseName: "Klimmzüge", target: 5, repsPerSet: 5, day: day, done: 3)
        #expect(state.done(at: day.addingTimeInterval(3_600), calendar: calendar) == 3)
        #expect(state.done(at: day.addingTimeInterval(90_000), calendar: calendar) == 0)
    }
}

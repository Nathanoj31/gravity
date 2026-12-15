import Domain
import Foundation
import Testing
import WatchLink

struct WatchLinkCodingTests {
    @Test func stateSurvivesTheTripToTheWatch() throws {
        let state = WatchWorkoutState(
            isActive: true,
            title: "Push",
            startedAt: Date(timeIntervalSince1970: 1_000),
            current: WatchWorkoutState.CurrentSet(
                setID: UUID(),
                exerciseName: "Butterfly",
                label: "Satz 2 von 4",
                load: 45,
                reps: 10,
                hasLoad: true,
                weights: .stack(minimum: 5, maximum: 100, step: 5)
            ),
            restStartedAt: Date(timeIntervalSince1970: 1_100),
            restEndsAt: Date(timeIntervalSince1970: 1_190)
        )
        let decoded = try #require(WatchLinkCoding.state(from: WatchLinkCoding.message(for: state)))
        #expect(decoded == state)
        #expect(decoded.current?.weights.next(after: 45) == 50)
    }

    @Test func commandsSurviveTheTripToThePhone() throws {
        let id = UUID()
        let commands: [WatchCommand] = [
            .completeSet(setID: id, load: 47.5, reps: 8),
            .skipRest,
            .extendRest,
            .heartRate(beatsPerMinute: 132, date: Date(timeIntervalSince1970: 2_000)),
            .requestState,
            .startPlanDay(id: id),
        ]
        for command in commands {
            #expect(WatchLinkCoding.command(from: WatchLinkCoding.message(for: command)) == command)
        }
        // Ein Stand ist kein Befehl und umgekehrt.
        #expect(WatchLinkCoding.command(from: WatchLinkCoding.message(for: WatchWorkoutState.inactive)) == nil)
    }

    @Test func restIntervalEndsWithTheTimer() {
        let start = Date(timeIntervalSince1970: 0)
        let state = WatchWorkoutState(isActive: true, restStartedAt: start, restEndsAt: start.addingTimeInterval(90))
        #expect(state.restInterval(at: start.addingTimeInterval(30)) != nil)
        #expect(state.restInterval(at: start.addingTimeInterval(91)) == nil)
        #expect(state.isAllDone)
    }
}

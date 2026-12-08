import Domain
import Testing

/// EMOM/AMRAP-Timer (CA-10).
struct IntervalTimerTests {
    @Test func emomCountsIntervals() {
        let config = IntervalTimerConfig(mode: .emom, minutes: 10, intervalSeconds: 60)
        #expect(config.intervalCount == 10)
        let status = config.status(elapsed: 125)
        #expect(status.interval == 3)
        #expect(status.remainingInInterval == 55)
        #expect(!status.isFinished)
        #expect(config.status(elapsed: 600).isFinished)
        #expect(config.status(elapsed: 700).interval == 10)
        #expect(config.summary(rounds: nil, completedSeconds: 600) == "EMOM 10 × 1 min")
    }

    @Test func emomWithOddIntervalEndsWithTotal() {
        let config = IntervalTimerConfig(mode: .emom, minutes: 5, intervalSeconds: 90)
        #expect(config.intervalCount == 4)
        // Letztes Intervall ist kürzer: 270–300 s.
        #expect(config.status(elapsed: 280).remainingInInterval == 20)
    }

    @Test func amrapCountsDownTheWholeTime() {
        let config = IntervalTimerConfig(mode: .amrap, minutes: 12)
        let status = config.status(elapsed: 60)
        #expect(status.interval == 1)
        #expect(status.remainingTotal == 660)
        #expect(config.summary(rounds: 7, completedSeconds: 720) == "AMRAP 12 min: 7 Runden")
        #expect(config.summary(rounds: 1, completedSeconds: 720) == "AMRAP 12 min: 1 Runde")
    }
}

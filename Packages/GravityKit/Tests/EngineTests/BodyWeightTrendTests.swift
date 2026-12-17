import Foundation
import InsightsEngine
import Testing

struct BodyWeightTrendTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func value(_ day: Double, _ value: Double) -> DatedValue {
        DatedValue(date: start.addingTimeInterval(day * 86_400), value: value)
    }

    @Test func averagesTheLastSevenDays() {
        let trend = BodyWeightTrend(windowDays: 7)
        let smoothed = trend.smoothed([value(8, 80), value(0, 82), value(3, 81)])
        let values = smoothed.map { $0.value }
        // Tag 8: Tag 0 liegt außerhalb des Fensters, nur Tag 3 und 8 zählen.
        #expect(values == [82, 81.5, 80.5])
    }

    @Test func changeComparesSmoothedValues() throws {
        let trend = BodyWeightTrend(windowDays: 1)
        let values = [value(0, 84), value(10, 83), value(30, 82)]
        let change = try #require(trend.change(values, overDays: 30))
        #expect(abs(change + 2) < 0.0001)
        #expect(trend.change([value(0, 80)], overDays: 30) == nil)
        #expect(trend.change([], overDays: 30) == nil)
    }

    /// Jonathans Beispiel: 63,0 → 63,2, dann 63,2 doppelt aus zwei Apps.
    /// Groß steht der letzte Wert (63,2), der Trend zählt das Doppel nur einmal (63,1).
    @Test func latestIsTheLastMeasurementAndDuplicatesCountOnce() throws {
        let values = [value(0, 63), value(1, 63.2), value(1, 63.2)]
        #expect(BodyWeightTrend.latest(values)?.value == 63.2)
        let smoothed = BodyWeightTrend().smoothed(values)
        #expect(smoothed.count == 2)
        let last = try #require(smoothed.last)
        #expect(abs(last.value - 63.1) < 1e-9)
    }

    /// Diagramm und Veränderung nutzen die echten Werte: 63,0 → 63,2 = +0,2 (nicht +0,1 aus dem Ø).
    @Test func measuredChangeUsesRealValues() throws {
        let values = [value(0, 63), value(7, 63.2), value(7, 63.2)]
        let change = try #require(BodyWeightTrend.measuredChange(values, overDays: 30))
        #expect(abs(change - 0.2) < 1e-9)
        #expect(BodyWeightTrend.measuredChange([value(0, 63)], overDays: 30) == nil)
    }
}

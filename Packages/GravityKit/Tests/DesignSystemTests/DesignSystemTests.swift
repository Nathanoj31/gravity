@testable import DesignSystem
import Testing

struct SegmentGaugeTests {
    @Test(arguments: [
        (0.0, 0),
        (0.04, 0),
        (0.05, 1),
        (0.42, 4),
        (0.96, 10),
        (1.0, 10),
        (-0.5, 0),
        (1.7, 10),
    ])
    func filledSegmentsAreRoundedAndClamped(fraction: Double, expected: Int) {
        #expect(SegmentGauge.filledSegments(fraction: fraction, segments: 10) == expected)
    }
}

struct RecoveryLevelTests {
    @Test(arguments: [
        (0.0, RecoveryLevel.strained),
        (39.9, RecoveryLevel.strained),
        (40.0, RecoveryLevel.recovering),
        (79.9, RecoveryLevel.recovering),
        (80.0, RecoveryLevel.recovered),
        (100.0, RecoveryLevel.recovered),
    ])
    func mapsPercentToLevel(percent: Double, expected: RecoveryLevel) {
        #expect(RecoveryLevel(percent: percent) == expected)
    }
}

struct ColorTests {
    @Test func parsesHexComponents() {
        let components = RGBComponents(hex: 0xFF3030)
        #expect(components.red == 1)
        #expect(components.green == 48.0 / 255)
        #expect(components.blue == 48.0 / 255)
    }
}

struct ChartPointTests {
    @Test func paddedDomainAddsRoomAroundValues() {
        let domain = ChartPoint.paddedDomain(ChartPoint.indexed([10, 20]))
        #expect(domain.lowerBound < 10)
        #expect(domain.upperBound > 20)
    }

    @Test func paddedDomainHandlesFlatAndEmptyData() {
        let flat = ChartPoint.paddedDomain(ChartPoint.indexed([5, 5]))
        #expect(flat.lowerBound < 5 && flat.upperBound > 5)
        #expect(ChartPoint.paddedDomain([]) == 0...1)
    }
}

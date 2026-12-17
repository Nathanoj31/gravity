import Domain
import Foundation
import Testing

struct MeasurementDuplicatesTests {
    private struct Value {
        var date: Date
        var value: Double
    }

    private let start = Date(timeIntervalSince1970: 1_000_000)

    @Test func sameValueAtSameTimeCountsOnce() {
        let values = [
            Value(date: start, value: 63),
            Value(date: start.addingTimeInterval(86_400), value: 63.2),
            Value(date: start.addingTimeInterval(86_410), value: 63.200_01),
        ]
        let unique = MeasurementDuplicates.unique(values, value: \.value, date: \.date)
        #expect(unique.map(\.value) == [63, 63.2])
    }

    @Test func differentValueOrLaterTimeStays() {
        let values = [
            Value(date: start, value: 63.2),
            Value(date: start.addingTimeInterval(30), value: 63.4),
            Value(date: start.addingTimeInterval(3_600), value: 63.2),
        ]
        let unique = MeasurementDuplicates.unique(values, value: \.value, date: \.date)
        #expect(unique.count == 3)
    }
}

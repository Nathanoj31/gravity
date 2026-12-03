import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct BodyMeasurementRepositoryTests {
    private let container: ModelContainer
    private let repository: SwiftDataBodyMeasurementRepository

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        repository = SwiftDataBodyMeasurementRepository(context: container.mainContext)
    }

    @Test func latestReturnsNewestValueOfKind() throws {
        let base = Date(timeIntervalSince1970: 1_000_000)
        try repository.add(.bodyWeight, value: 82.0, at: base)
        try repository.add(.bodyWeight, value: 81.4, at: base.addingTimeInterval(86_400))
        try repository.add(.waist, value: 84, at: base.addingTimeInterval(172_800))

        #expect(try repository.latest(.bodyWeight)?.value == 81.4)
        #expect(try repository.latest(.bodyFat) == nil)
    }

    @Test func measurementsAreOldestFirst() throws {
        let base = Date(timeIntervalSince1970: 1_000_000)
        try repository.add(.bodyWeight, value: 81.0, at: base.addingTimeInterval(86_400))
        try repository.add(.bodyWeight, value: 82.0, at: base)

        #expect(try repository.measurements(of: .bodyWeight).map(\.value) == [82.0, 81.0])
    }
}

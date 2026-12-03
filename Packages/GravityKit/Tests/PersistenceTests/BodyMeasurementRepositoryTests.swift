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

    @Test func customMeasurementsAndHealthIDs() throws {
        let base = Date(timeIntervalSince1970: 1_000_000)
        try repository.add(.custom, value: 31, at: base, customName: " Unterarm ", healthKitID: nil)
        try repository.add(.custom, value: 40, at: base, customName: "Bizeps kalt", healthKitID: nil)
        try repository.add(.bodyWeight, value: 80, at: base, customName: "ignoriert", healthKitID: "abc")

        #expect(try repository.customNames() == ["Bizeps kalt", "Unterarm"])
        let forearm = try repository.measurements(customName: "Unterarm").map { $0.value }
        #expect(forearm == [31])
        let fromHealth = try #require(try repository.measurement(healthKitID: "abc"))
        #expect(fromHealth.customName == nil)

        try repository.update(fromHealth, value: 79.5, date: base.addingTimeInterval(60))
        #expect(try repository.latest(.bodyWeight)?.value == 79.5)
    }
}

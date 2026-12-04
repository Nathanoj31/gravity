@testable import DesignSystem
import Domain
import Foundation
import Testing

struct BodyModelTests {
    private func bundledModel() throws -> BodyModel {
        try BodyModel.bundled.get()
    }

    @Test func bundledModelContainsEveryMuscleGroup() throws {
        let muscles = try Set(bundledModel().parts.compactMap(\.muscle))
        #expect(muscles == Set(MuscleGroup.allCases))
    }

    @Test func bundledModelHasSkinAndValidTriangles() throws {
        let parts = try bundledModel().parts
        #expect(parts.contains { $0.name == "skin" })
        for part in parts {
            #expect(!part.indices.isEmpty)
            #expect(part.indices.count.isMultiple(of: 3))
            #expect(part.positions.count == part.normals.count)
        }
    }

    @Test func bundledModelIsStandingAtExpectedHeight() throws {
        let heights = try bundledModel().parts.flatMap { $0.positions.map(\.y) }
        let top = try #require(heights.max())
        let bottom = try #require(heights.min())
        #expect(abs(top - BodyModel.height) < 0.05)
        #expect(abs(bottom) < 0.03)
    }

    @Test func rejectsForeignData() {
        #expect(throws: BodyModel.LoadError.invalidFormat) {
            try BodyModel(data: Data("kein Modell".utf8))
        }
    }

    @Test func rejectsTruncatedData() {
        // Kopf und Teilezahl 1, aber kein Teil dahinter.
        let data = Data("GBM2".utf8) + Data([1, 0, 0, 0])
        #expect(throws: BodyModel.LoadError.invalidFormat) {
            try BodyModel(data: data)
        }
    }
}

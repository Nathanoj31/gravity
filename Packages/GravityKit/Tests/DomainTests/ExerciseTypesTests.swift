import Domain
import Testing

struct RepRangeTests {
    @Test func acceptsValidRange() throws {
        let range = try #require(RepRange(lower: 8, upper: 12))
        #expect(range.contains(8))
        #expect(range.contains(12))
        #expect(!range.contains(7))
        #expect(!range.contains(13))
        #expect(range.displayText == "8–12")
    }

    @Test func singleValueRangeDisplaysOneNumber() throws {
        let range = try #require(RepRange(lower: 5, upper: 5))
        #expect(range.displayText == "5")
    }

    @Test func rejectsInvalidRanges() {
        #expect(RepRange(lower: 0, upper: 5) == nil)
        #expect(RepRange(lower: 12, upper: 8) == nil)
    }
}

struct SetTypeTests {
    @Test func warmupDoesNotCountTowardWorkingVolume() {
        #expect(!SetType.warmup.countsTowardWorkingVolume)
        #expect(SetType.working.countsTowardWorkingVolume)
        #expect(SetType.drop.countsTowardWorkingVolume)
        #expect(SetType.failure.countsTowardWorkingVolume)
    }

    @Test func onlyOwnSetsCountTowardStatistics() {
        #expect(SetParticipant.user.countsTowardStatistics)
        #expect(!SetParticipant.partner.countsTowardStatistics)
    }
}

struct MuscleGroupTests {
    @Test func containsAllGroupsFromRequirements() {
        // BO-05 nennt 17 Muskelgruppen.
        #expect(MuscleGroup.allCases.count == 17)
    }

    @Test func displayNamesAreUnique() {
        let names = MuscleGroup.allCases.map(\.displayName)
        #expect(Set(names).count == names.count)
    }

    @Test func secondaryMusclesCountHalf() {
        #expect(MuscleRole.primary.volumeFactor == 1)
        #expect(MuscleRole.secondary.volumeFactor == 0.5)
    }
}

struct ExerciseKindTests {
    @Test func bodyweightKindsUseBodyweight() {
        let usingBodyweight = ExerciseKind.allCases.filter(\.usesBodyweight)
        #expect(Set(usingBodyweight) == [.bodyweight, .weightedBodyweight, .assistedBodyweight])
    }
}

struct PainSeverityTests {
    @Test(arguments: [(-3, 1), (1, 1), (3, 3), (5, 5), (9, 5)])
    func clampsToValidRange(input: Int, expected: Int) {
        #expect(PainSeverity(input).value == expected)
    }
}

struct BodyMeasurementKindTests {
    @Test func unitsMatchKinds() {
        #expect(BodyMeasurementKind.bodyWeight.unit == .kilograms)
        #expect(BodyMeasurementKind.bodyFat.unit == .percent)
        #expect(BodyMeasurementKind.waist.unit == .centimeters)
    }
}

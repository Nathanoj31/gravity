import Domain
import Testing

struct WeightUnitTests {
    @Test func kilogramsStayUnchanged() {
        #expect(WeightUnit.kilograms.value(fromKilograms: 82.5) == 82.5)
        #expect(WeightUnit.kilograms.kilograms(from: 82.5) == 82.5)
    }

    @Test func convertsKilogramsToPounds() {
        #expect(abs(WeightUnit.pounds.value(fromKilograms: 100) - 220.462_262_18) < 0.000_001)
    }

    @Test(arguments: [0.0, 2.5, 20, 142.5])
    func poundsRoundTrip(kilograms: Double) {
        let pounds = WeightUnit.pounds.value(fromKilograms: kilograms)
        #expect(abs(WeightUnit.pounds.kilograms(from: pounds) - kilograms) < 0.000_001)
    }
}

struct DistanceUnitTests {
    @Test func convertsMetersToKilometers() {
        #expect(DistanceUnit.kilometers.value(fromMeters: 5_000) == 5)
        #expect(DistanceUnit.kilometers.meters(from: 2.5) == 2_500)
    }

    @Test func convertsMetersToMiles() {
        #expect(abs(DistanceUnit.miles.value(fromMeters: 1_609.344) - 1) < 0.000_001)
        #expect(abs(DistanceUnit.miles.meters(from: 3) - 4_828.032) < 0.000_001)
    }
}

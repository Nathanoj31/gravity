import DesignSystem
import Domain
import Testing

struct MetricKindTests {
    @Test func weightStepsSnapToTheGrid() {
        let kind = MetricKind.weight(step: 2.5)
        #expect(kind.stepped(80, increase: true) == 82.5)
        #expect(kind.stepped(81, increase: true) == 82.5)
        #expect(kind.stepped(81, increase: false) == 80)
        #expect(kind.stepped(0, increase: false) == 0)
        #expect(kind.stepped(nil, increase: true) == 2.5)
    }

    @Test func distanceIsShownInKilometers() {
        #expect(MetricKind.meters.format(2_400) == "2,4")
        #expect(MetricKind.meters.parse("3,5") == 3_500)
        #expect(abs(MetricKind.meters.stepped(2_400, increase: true) - 2_500) < 0.000_001)
    }

    @Test func speedIsShownInKilometersPerHour() {
        let stored = MetricKind.speed.parse("10,8") ?? 0
        #expect(abs(stored - 3) < 0.000_001)
        #expect(MetricKind.speed.format(3) == "10,8")
    }

    @Test(arguments: [("1:30", 90.0), ("12", 720.0), ("1:00:00", 3_600.0), ("1,5", 90.0)])
    func durationAcceptsClockAndMinutes(text: String, seconds: Double) {
        #expect(MetricKind.seconds.parse(text) == seconds)
    }

    @Test func rejectsInvalidInput() {
        #expect(MetricKind.reps.parse("abc") == nil)
        #expect(MetricKind.reps.parse("-3") == nil)
        #expect(MetricKind.seconds.parse("1::2") == nil)
        #expect(MetricKind.weight(step: 2.5).parse("") == nil)
    }

    @Test func wheelCoversRangeInSteps() {
        let values = MetricKind.weight(step: 2.5).wheelValues
        #expect(values.first == 0)
        #expect(values.last == 400)
        #expect(values.count == 161)
    }

    /// Gewichtsschritt 0,25 kg hätte 1.601 Zeilen: Das Rad hängte die App auf (Absturz 14.12.2026).
    @Test func fineStepsAreCoarsenedForTheWheel() {
        let values = MetricKind.weight(step: 0.25).wheelValues
        #expect(values.count <= MetricKind.maxWheelCount + 1)
        #expect(values.first == 0)
        #expect(values.last == 400)
        #expect(MetricKind.seconds.wheelValues.count == 721)
    }
}

struct FormatTests {
    @Test func formatsGermanNumbers() {
        #expect(GravityFormat.weight(82.5) == "82,5 kg")
        #expect(GravityFormat.volume(12_450.4) == "12.450 kg")
        #expect(GravityFormat.clock(75) == "1:15")
        #expect(GravityFormat.clock(3_725) == "1:02:05")
        #expect(GravityFormat.duration(3_900) == "1 h 05 min")
    }

    @Test func describesSets() {
        #expect(SetValuesFormat.describe(SetValues(weight: 80, reps: 8, rir: 2), kind: .weightReps) == "80 kg × 8 · RIR 2")
        #expect(SetValuesFormat.describe(SetValues(reps: 6, addedWeight: 10), kind: .weightedBodyweight) == "+10 kg × 6")
        #expect(SetValuesFormat.describe(SetValues(durationSeconds: 1_200, distanceMeters: 3_200), kind: .cardio) == "20:00 · 3,2 km")
    }
}

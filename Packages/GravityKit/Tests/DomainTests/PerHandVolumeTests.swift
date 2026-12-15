import Domain
import Testing

/// Kurzhantel „je Hand“: 2 × 20 kg zählt im Volumen als 40 kg (Ideenliste 15.12.2026).
struct PerHandVolumeTests {
    @Test func perHandCountsTwice() {
        var values = SetValues(weight: 20, reps: 10)
        #expect(SetLoad.volume(kind: .weightReps, values: values, bodyweight: nil) == 200)
        values.implementCount = 2
        #expect(SetLoad.volume(kind: .weightReps, values: values, bodyweight: nil) == 400)
        // Gewicht und Bestwerte bleiben beim eingetragenen Wert.
        #expect(SetLoad.effectiveWeight(kind: .weightReps, values: values, bodyweight: nil) == 20)
    }

    @Test func totalsUseTheFactor() {
        var values = SetValues(weight: 20, reps: 10)
        values.implementCount = 2
        let totals = WorkoutTotals(sets: [LoggedSet(kind: .weightReps, values: values)])
        #expect(totals.volume == 400)
    }

    @Test func onlyWeightRepsUsesTheFactor() {
        var values = SetValues(reps: 10, addedWeight: 10)
        values.implementCount = 2
        #expect(SetLoad.volumeFactor(kind: .weightedBodyweight, values: values) == 1)
    }
}

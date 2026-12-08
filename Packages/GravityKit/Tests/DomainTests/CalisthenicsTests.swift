import Domain
import Testing

/// Gesamtlast, Weste und Band (CA-03, CA-04, CA-06).
struct CalisthenicsTests {
    @Test func wornLoadRoundTripsThroughText() throws {
        let load = WornLoad(kind: .vest, kilograms: 10)
        #expect(WornLoad(rawValue: load.rawValue) == load)
        #expect(WornLoad(rawValue: nil) == nil)
        #expect(WornLoad(rawValue: "vest:0") == nil)
        #expect(WornLoad(rawValue: "hat:5") == nil)
    }

    @Test func bodyweightCountsVestAndBand() {
        var values = SetValues(reps: 10)
        #expect(SetLoad.effectiveWeight(kind: .bodyweight, values: values, bodyweight: 80) == 80)
        values.addedWeight = 10
        #expect(SetLoad.effectiveWeight(kind: .bodyweight, values: values, bodyweight: 80) == 90)
        #expect(SetLoad.volume(kind: .bodyweight, values: values, bodyweight: 80) == 900)
        values.addedWeight = nil
        values.assistWeight = ResistanceBand.red.assistKilograms
        #expect(SetLoad.effectiveWeight(kind: .bodyweight, values: values, bodyweight: 80) == 65)
        values.assistWeight = 200
        #expect(SetLoad.effectiveWeight(kind: .bodyweight, values: values, bodyweight: 80) == 0)
    }

    @Test func kippingNeverCountsForRecords() {
        var set = LoggedSet(kind: .bodyweight, values: SetValues(reps: 12), bodyweight: 80)
        #expect(set.countsForRecords)
        set.technique.quality = .kipping
        #expect(set.countsTowardStatistics)
        #expect(!set.countsForRecords)
    }

    @Test func bandsGetStrongerInOrder() {
        let assists = ResistanceBand.allCases.map(\.assistKilograms)
        #expect(assists == assists.sorted())
    }
}

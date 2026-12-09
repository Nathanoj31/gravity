import Domain
import Foundation
import Testing

/// Satz-Vergleich zum letzten Mal (WO-31) und angeheftete Notizen (EX-13).
struct SetComparisonAndNotesTests {
    @Test func comparesLoadBeforeReps() {
        let last = SetValues(weight: 80, reps: 8)
        #expect(SetComparison.make(current: SetValues(weight: 82.5, reps: 6), last: last, kind: .weightReps) == .load(2.5))
        #expect(SetComparison.make(current: SetValues(weight: 80, reps: 9), last: last, kind: .weightReps) == .reps(1))
        #expect(SetComparison.make(current: SetValues(weight: 77.5, reps: 8), last: last, kind: .weightReps) == .load(-2.5))
    }

    @Test func sameAsLastTimeShowsNothing() {
        let last = SetValues(weight: 80, reps: 8)
        #expect(SetComparison.make(current: last, last: last, kind: .weightReps) == nil)
        #expect(SetComparison.make(current: last, last: nil, kind: .weightReps) == nil)
        #expect(SetComparison.make(current: SetValues(durationSeconds: 600), last: SetValues(durationSeconds: 300), kind: .cardio) == nil)
    }

    @Test func calisthenicsComparisons() {
        let weighted = SetComparison.make(
            current: SetValues(reps: 6, addedWeight: 10),
            last: SetValues(reps: 6),
            kind: .weightedBodyweight
        )
        #expect(weighted == .load(10))
        #expect(weighted?.isProgress == true)

        let assisted = SetComparison.make(
            current: SetValues(reps: 8, assistWeight: 15),
            last: SetValues(reps: 8, assistWeight: 25),
            kind: .assistedBodyweight
        )
        #expect(assisted == .assist(-10))
        #expect(assisted?.isProgress == true)

        let hold = SetComparison.make(current: SetValues(durationSeconds: 25), last: SetValues(durationSeconds: 20), kind: .duration)
        #expect(hold == .seconds(5))
    }

    @Test func pinnedNotesRoundTrip() {
        let first = UUID()
        let second = UUID()
        var pinned = PinnedNotes()
        pinned.set(true, for: first)
        pinned.set(true, for: second)
        pinned.set(false, for: second)
        let restored = PinnedNotes(storage: pinned.storage)
        #expect(restored.contains(first))
        #expect(!restored.contains(second))
        #expect(PinnedNotes(storage: "kein-uuid,\(first.uuidString)").ids == [first])
    }

    @Test func pinnedNotesForgetDeletedNotes() {
        let kept = UUID()
        var pinned = PinnedNotes(ids: [kept, UUID()])
        pinned.keep(only: [kept])
        #expect(pinned.ids == [kept])
    }
}

import Domain
import Foundation
import StrengthEngine
import Testing

struct ExerciseProgressTests {
    private let day = Date(timeIntervalSince1970: 1_764_756_000)
    private let comparer = ExerciseProgressComparer()

    private func session(_ sets: [(Double, Int)]) -> ExerciseSession {
        ExerciseSession(date: day, sets: sets.map { LoggedSet(kind: .weightReps, values: SetValues(weight: $0.0, reps: $0.1)) })
    }

    private func hold(_ seconds: [Double]) -> ExerciseSession {
        ExerciseSession(date: day, sets: seconds.map { LoggedSet(kind: .duration, values: SetValues(durationSeconds: $0)) })
    }

    @Test func firstTimeIsNew() {
        #expect(comparer.progress(of: session([(80, 8)]), previous: nil) == .new)
    }

    @Test func moreWeightOrRepsIsBetter() {
        let last = session([(80, 8), (80, 8), (80, 8)])
        #expect(comparer.progress(of: session([(82.5, 8), (80, 8), (80, 8)]), previous: last) == .better)
        #expect(comparer.progress(of: session([(80, 9), (80, 8), (80, 8)]), previous: last) == .better)
    }

    @Test func sameTopWithMoreVolumeIsBetter() {
        let last = session([(80, 8), (80, 6)])
        #expect(comparer.progress(of: session([(80, 8), (80, 8)]), previous: last) == .better)
    }

    @Test func repeatingLastTimeIsSame() {
        let last = session([(80, 8), (80, 8)])
        #expect(comparer.progress(of: session([(80, 8), (80, 8)]), previous: last) == .same)
        // Ein Satz weniger bei gleicher Spitze ist kein Rückschritt; fehlende Plan-Sätze zählen woanders.
        #expect(comparer.progress(of: session([(80, 8)]), previous: last) == .same)
    }

    @Test func weakerTopIsWorse() {
        let last = session([(80, 8), (80, 8)])
        #expect(comparer.progress(of: session([(75, 8), (75, 8)]), previous: last) == .worse)
    }

    @Test func holdsCompareSeconds() {
        #expect(comparer.progress(of: hold([25]), previous: hold([20])) == .better)
        #expect(comparer.progress(of: hold([20]), previous: hold([20])) == .same)
        #expect(comparer.progress(of: hold([15]), previous: hold([20])) == .worse)
    }
}

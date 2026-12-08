import Domain
import Foundation
import StrengthEngine
import Testing

/// Bestleistungen bei Calisthenics: nur saubere Sätze, je Griff getrennt, längstes Halten (CA-02, CA-07, CA-08).
struct CalisthenicsRecordTests {
    private let day = Date(timeIntervalSince1970: 1_764_756_000)

    private func pullUps(_ reps: [Int], grip: Grip? = nil, quality: RepQuality = .clean, offsetDays: Int = 0) -> ExerciseSession {
        ExerciseSession(
            date: day.addingTimeInterval(Double(offsetDays) * 86_400),
            sets: reps.map {
                LoggedSet(
                    kind: .bodyweight,
                    values: SetValues(reps: $0),
                    bodyweight: 80,
                    technique: SetTechnique(grip: grip, quality: quality)
                )
            }
        )
    }

    @Test func kippingSetsAreNoRecords() {
        let finder = PersonalRecordFinder()
        let records = finder.records(in: [pullUps([8]), pullUps([15], quality: .kipping)])
        #expect(records.mostReps == 8)
        let new = finder.newRecords(in: pullUps([15], quality: .kipping, offsetDays: 2), history: [pullUps([8])])
        #expect(new.isEmpty)
    }

    @Test func gripsKeepSeparateRecords() {
        let finder = PersonalRecordFinder()
        let history = [pullUps([10]), pullUps([6], grip: .wide)]
        let byGrip = finder.recordsByGrip(in: history)
        #expect(byGrip[nil]?.mostReps == 10)
        #expect(byGrip[.wide]?.mostReps == 6)
        // 8 weite Wdh. schlagen die 6 weiten, obwohl der Standardgriff 10 hat.
        let new = finder.newRecords(in: pullUps([8], grip: .wide, offsetDays: 3), history: history)
        #expect(new.contains(.mostReps))
        // Ein neuer Griff ohne Verlauf feiert noch nichts.
        #expect(finder.newRecords(in: pullUps([3], grip: .underhand, offsetDays: 3), history: history).isEmpty)
    }

    @Test func longestHoldIsARecord() {
        let finder = PersonalRecordFinder()
        func hold(_ seconds: Double, offsetDays: Int) -> ExerciseSession {
            ExerciseSession(
                date: day.addingTimeInterval(Double(offsetDays) * 86_400),
                sets: [LoggedSet(kind: .duration, values: SetValues(durationSeconds: seconds))]
            )
        }
        #expect(finder.records(in: [hold(12, offsetDays: 0), hold(18, offsetDays: 1)]).longestHold == 18)
        #expect(finder.newRecords(in: hold(20, offsetDays: 2), history: [hold(18, offsetDays: 1)]) == [.longestHold])
    }
}

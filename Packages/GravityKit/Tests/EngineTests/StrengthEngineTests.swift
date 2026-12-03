import Domain
import Foundation
import StrengthEngine
import Testing

struct StrengthEngineTests {
    private let day = Date(timeIntervalSince1970: 1_764_756_000)

    private func session(_ sets: [(Double, Int)], conversion: VariantConversion = .identity, offsetDays: Int = 0) -> ExerciseSession {
        ExerciseSession(
            date: day.addingTimeInterval(Double(offsetDays) * 86_400),
            sets: sets.map { LoggedSet(kind: .weightReps, values: SetValues(weight: $0.0, reps: $0.1)) },
            conversion: conversion
        )
    }

    @Test func epleyFollowsTheFormula() throws {
        let rule = OneRepMax()
        #expect(rule.estimate(weight: 100, reps: 1) == 100)
        #expect(try #require(rule.estimate(weight: 100, reps: 10)) == 100 * (1 + 10.0 / 30))
        #expect(rule.estimate(weight: 100, reps: 13) == nil)
        #expect(rule.estimate(weight: 0, reps: 5) == nil)
        let estimate = try #require(rule.estimate(weight: 80, reps: 6))
        #expect(abs(rule.weight(forReps: 6, oneRepMax: estimate) - 80) < 0.0001)
    }

    @Test func bestOneRepMaxIgnoresWarmupsAndNormalizesVariants() throws {
        var sets = session([(60, 5), (80, 8)], conversion: VariantConversion(factor: 0.5, offset: 10))
        sets.sets[0].type = .warmup
        sets.sets[0].values.weight = 200
        // 80 kg auf dem Gerät = 50 kg Referenz; 50 × (1 + 8/30) = 63,33.
        let best = try #require(OneRepMax().best(in: sets))
        #expect(abs(best - 50 * (1 + 8.0 / 30)) < 0.0001)
    }

    @Test func bodyweightUsesStoredBodyweight() {
        let set = LoggedSet(kind: .weightedBodyweight, values: SetValues(reps: 10, addedWeight: 20), bodyweight: 80)
        let session = ExerciseSession(date: day, sets: [set], conversion: VariantConversion(factor: 2))
        #expect(session.volume == 1_000)
    }

    @Test func findsAllRecordKinds() {
        let history = [session([(80, 8), (80, 7)]), session([(85, 5)], offsetDays: 3)]
        let today = session([(85, 6), (80, 9)], offsetDays: 7)
        let finder = PersonalRecordFinder()

        let records = finder.records(in: history)
        #expect(records.heaviestWeight == 85)
        #expect(records.mostRepsByWeight[80] == 8)
        #expect(records.bestSessionVolume == Double(80 * 15))

        let new = finder.newRecords(in: today, history: history)
        #expect(new == [.mostReps, .bestSetVolume, .bestSessionVolume, .bestOneRepMax])
        #expect(finder.newRecords(in: today, history: []).isEmpty)
    }

    @Test func muscleVolumeCountsSecondaryHalf() {
        let load = MuscleVolumeCalculator().load(of: [
            (session([(100, 10), (100, 10)]), [.chest: .primary, .triceps: .secondary]),
        ])
        #expect(load[.chest] == MuscleLoad(sets: 2, volume: 2_000))
        #expect(load[.triceps] == MuscleLoad(sets: 1, volume: 1_000))
        #expect(MuscleBalance.ratio(load, [.chest], versus: [.triceps]) == 2.0 / 3)
    }

    @Test func variantConversionCalibrates() throws {
        let single = try #require(VariantConversion.calibrated(pairs: [(variant: 50, reference: 40)]))
        #expect(single.factor == 0.8)
        let double = try #require(VariantConversion.calibrated(pairs: [(variant: 50, reference: 40), (variant: 100, reference: 70)]))
        #expect(abs(double.factor - 0.6) < 1e-9)
        #expect(abs(double.offset - 10) < 1e-9)
        #expect(abs(double.denormalized(double.normalized(73)) - 73) < 1e-9)
    }
}

import Domain
import Foundation
import Testing

struct AvailableWeightsTests {
    @Test func stackHasEvenStagesWithAddOn() {
        let weights = AvailableWeights.stack(minimum: 5, maximum: 20, step: 5, addOn: 2.5)
        #expect(weights.weights == [5, 7.5, 10, 12.5, 15, 17.5, 20, 22.5])
        #expect(weights.contains(12.5))
        #expect(!weights.contains(13))
    }

    @Test func neighborsAndNearestUseRealStages() {
        let weights = AvailableWeights.list([5, 10, 14, 18, 22.5])
        let neighbors = weights.neighbors(of: 16)
        #expect(neighbors.below == 14)
        #expect(neighbors.above == 18)
        #expect(weights.nearest(to: 16.5) == 18)
        #expect(weights.nearest(to: 16) == 14)
    }

    @Test func steppingStopsAtTheEnds() {
        let weights = AvailableWeights.list([5, 10, 15])
        #expect(weights.stepped(from: 10, by: 1) == 15)
        #expect(weights.stepped(from: 10, by: 5) == 15)
        #expect(weights.stepped(from: 10, by: -3) == 5)
        #expect(weights.stepped(from: nil, by: 1) == 5)
        // Ein Wert zwischen den Stufen springt auf die nächste echte Stufe.
        #expect(weights.stepped(from: 12, by: 1) == 15)
    }

    @Test func continuousAllowsEveryMultipleOfTheStep() {
        let weights = AvailableWeights.continuous(step: 2.5)
        #expect(!weights.isFixed)
        #expect(weights.contains(82.5))
        #expect(!weights.contains(81))
        #expect(weights.stepped(from: 80, by: 2) == 85)
        #expect(weights.next(after: 81) == 82.5)
    }

    @Test func platesCombineBothSides() {
        let weights = AvailableWeights.plates(base: 20, plates: [(weight: 10, pairs: 1), (weight: 2.5, pairs: 1)])
        #expect(weights.weights == [20, 25, 40, 45])
    }

    @Test func dropSetIsAboutTwentyPercentLighterOnARealStage() {
        let weights = AvailableWeights.stack(minimum: 5, maximum: 100, step: 5)
        #expect(weights.dropped(from: 60, by: 0.2) == 45)
        // Auch bei leichten Gewichten mindestens eine Stufe darunter.
        #expect(weights.dropped(from: 10, by: 0.2) == 5)
    }

    @Test func parsesGermanDecimalsAndSeparators() {
        #expect(AvailableWeights.parseList("5 10; 14,5 / 18\n22.5 x") == [5, 10, 14.5, 18, 22.5])
        let stored = AvailableWeights.storageString([10, 5, 5])
        #expect(AvailableWeights.parseList(stored) == [5, 10])
    }

    @Test func variantDraftPrefersCustomListThenPlatesThenStack() {
        var draft = VariantDraft(name: "Butterfly", weightStep: 5, minimumWeight: 5, maximumWeight: 15)
        #expect(draft.availableWeights(plates: []).weights == [5, 10, 15])
        draft.customWeights = [4, 9]
        #expect(draft.availableWeights(plates: []).weights == [4, 9])
        draft.customWeights = []
        draft.minimumWeight = nil
        #expect(!draft.availableWeights(plates: []).isFixed)
    }
}

struct RestStatisticsTests {
    private let start = Date(timeIntervalSince1970: 0)

    @Test func subtractsEstimatedSetDurationAndSkipsBreaks() throws {
        let completions = [
            RestStatistics.Completion(date: start, reps: 8),
            // 2:30 nach dem ersten Haken, 10 Wdh. à 3 s → 2:00 Pause.
            RestStatistics.Completion(date: start.addingTimeInterval(150), reps: 10),
            // Doppeltipp: zählt nicht.
            RestStatistics.Completion(date: start.addingTimeInterval(152), reps: 10),
            // 20 Minuten später: Unterbrechung, zählt nicht.
            RestStatistics.Completion(date: start.addingTimeInterval(1_352), reps: 10),
            // 3:30 später, 10 Wdh. → 3:00 Pause.
            RestStatistics.Completion(date: start.addingTimeInterval(1_562), reps: 10),
        ]
        let rest = try #require(RestStatistics(completions: completions))
        #expect(rest.count == 2)
        #expect(rest.averageSeconds == 150)
        #expect(rest.longestSeconds == 180)
    }

    @Test func backfilledWorkoutHasNoRests() {
        let completions = [RestStatistics.Completion(date: start, reps: 8), RestStatistics.Completion(date: start, reps: 8)]
        #expect(RestStatistics(completions: completions) == nil)
    }
}

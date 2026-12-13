import Domain
import Foundation
import Testing

struct SetLoadTests {
    @Test func weightRepsVolumeIsWeightTimesReps() {
        let values = SetValues(weight: 80, reps: 8)
        #expect(SetLoad.volume(kind: .weightReps, values: values, bodyweight: nil) == 640)
    }

    @Test func weightedBodyweightAddsBodyweight() {
        let values = SetValues(reps: 5, addedWeight: 20)
        #expect(SetLoad.effectiveWeight(kind: .weightedBodyweight, values: values, bodyweight: 80) == 100)
        #expect(SetLoad.volume(kind: .weightedBodyweight, values: values, bodyweight: 80) == 500)
    }

    @Test func assistedBodyweightSubtractsAssistance() {
        let values = SetValues(reps: 10, assistWeight: 30)
        #expect(SetLoad.volume(kind: .assistedBodyweight, values: values, bodyweight: 80) == 500)
    }

    @Test func bodyweightWithoutSnapshotHasNoVolume() {
        #expect(SetLoad.volume(kind: .bodyweight, values: SetValues(reps: 10), bodyweight: nil) == nil)
    }

    @Test func cardioHasNoVolume() {
        let values = SetValues(durationSeconds: 600, distanceMeters: 2_000)
        #expect(SetLoad.volume(kind: .cardio, values: values, bodyweight: 80) == nil)
    }
}

struct WorkoutTotalsTests {
    @Test func warmupsAndPartnerSetsDoNotCount() {
        let sets = [
            LoggedSet(kind: .weightReps, type: .warmup, values: SetValues(weight: 40, reps: 10)),
            LoggedSet(kind: .weightReps, values: SetValues(weight: 80, reps: 8)),
            LoggedSet(kind: .weightReps, participant: .partner, values: SetValues(weight: 60, reps: 8)),
            LoggedSet(kind: .bodyweight, values: SetValues(reps: 10), bodyweight: 80),
        ]
        let totals = WorkoutTotals(sets: sets)
        #expect(totals.workingSets == 2)
        #expect(totals.volume == 1_440)
    }

    @Test func unilateralSidesCountSeparately() {
        let sets = [
            LoggedSet(kind: .weightReps, side: .left, values: SetValues(weight: 20, reps: 10)),
            LoggedSet(kind: .weightReps, side: .right, values: SetValues(weight: 20, reps: 9)),
        ]
        let totals = WorkoutTotals(sets: sets)
        #expect(totals.workingSets == 2)
        #expect(totals.volume == 380)
    }

    @Test func sumsCardio() {
        let sets = [
            LoggedSet(kind: .cardio, values: SetValues(durationSeconds: 600, distanceMeters: 1_500)),
            LoggedSet(kind: .cardio, values: SetValues(durationSeconds: 300)),
        ]
        let totals = WorkoutTotals(sets: sets)
        #expect(totals.cardioSeconds == 900)
        #expect(totals.cardioMeters == 1_500)
    }
}

struct RestTimerTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    @Test func remainingTimeCountsDownFromEndDate() {
        let timer = RestTimer(startedAt: start, duration: 90)
        #expect(timer.remaining(at: start.addingTimeInterval(30)) == 60)
        #expect(timer.remaining(at: start.addingTimeInterval(200)) == 0)
        #expect(timer.isFinished(at: start.addingTimeInterval(90)))
        #expect(timer.progress(at: start.addingTimeInterval(45)) == 0.5)
    }

    @Test func adjustingNeverEndsBeforeNow() {
        let timer = RestTimer(startedAt: start, duration: 30)
        let now = start.addingTimeInterval(20)
        #expect(timer.adjusted(by: 15, now: now).endsAt == start.addingTimeInterval(45))
        #expect(timer.adjusted(by: -15, now: now).endsAt == now)
    }

    @Test func restPolicyUsesExerciseDefaultAndSkipsSupersets() {
        let policy = RestPolicy(defaultSeconds: 120, warmupSeconds: 60)
        #expect(policy.restSeconds(after: .working, exerciseDefault: 180, continuesSuperset: false) == 180)
        #expect(policy.restSeconds(after: .working, exerciseDefault: nil, continuesSuperset: false) == 120)
        #expect(policy.restSeconds(after: .warmup, exerciseDefault: 180, continuesSuperset: false) == 60)
        #expect(policy.restSeconds(after: .working, exerciseDefault: 180, continuesSuperset: true) == nil)
    }

    @Test func timerSurvivesEncoding() throws {
        let timer = RestTimer(startedAt: start, duration: 120)
        let decoded = try JSONDecoder().decode(RestTimer.self, from: JSONEncoder().encode(timer))
        #expect(decoded == timer)
    }
}

struct WeightIncrementTests {
    @Test func lightWeightsGetFinerSteps() {
        #expect(WeightIncrement.suggested(for: 5, deviceStep: 5) == 1.25)
        #expect(WeightIncrement.suggested(for: 20, deviceStep: 5) == 1.25)
        #expect(WeightIncrement.suggested(for: 40, deviceStep: 5) == 2.5)
    }

    @Test func heavyWeightsKeepDeviceStep() {
        #expect(WeightIncrement.suggested(for: 50, deviceStep: 5) == 5)
        #expect(WeightIncrement.suggested(for: 80, deviceStep: 2.5) == 2.5)
        #expect(WeightIncrement.suggested(for: nil, deviceStep: 5) == 5)
    }

    @Test func fixedWeightsKeepDeviceStep() {
        #expect(WeightIncrement.suggested(for: 10, deviceStep: 2, allowsFinerSteps: false) == 2)
    }

    @Test func quickInputUsesDynamicStepFromPlaceholder() {
        let suggestions = QuickInputSuggestions.make(
            kind: .weightReps,
            current: .empty,
            previousSet: nil,
            lastTime: SetValues(weight: 5, reps: 6),
            weightStep: 5,
            placeholder: SetValues(weight: 5, reps: 8)
        )
        #expect(suggestions.map(\.kind) == [.lastTime, .addWeight(1.25), .addRep])
        #expect(suggestions[1].values == SetValues(weight: 6.25, reps: 8))
    }

    @Test func lastTimeChipIsHiddenWhenPlaceholderMatches() {
        let lastTime = SetValues(weight: 80, reps: 8)
        let suggestions = QuickInputSuggestions.make(
            kind: .weightReps,
            current: .empty,
            previousSet: nil,
            lastTime: lastTime,
            weightStep: 2.5,
            placeholder: lastTime
        )
        #expect(!suggestions.contains { $0.kind == .lastTime })
    }
}

struct QuickInputTests {
    @Test func suggestsLastTimeAndIncreases() {
        let lastTime = SetValues(weight: 80, reps: 8)
        let suggestions = QuickInputSuggestions.make(
            kind: .weightReps,
            current: .empty,
            previousSet: nil,
            lastTime: lastTime,
            weightStep: 2.5
        )
        #expect(suggestions.map(\.kind) == [.lastTime, .addWeight(2.5), .addRep])
        #expect(suggestions[1].values == SetValues(weight: 82.5, reps: 8))
        #expect(suggestions[2].values == SetValues(weight: 80, reps: 9))
    }

    @Test func previousSetIsOfferedWhenDifferentFromLastTime() {
        let suggestions = QuickInputSuggestions.make(
            kind: .weightReps,
            current: .empty,
            previousSet: SetValues(weight: 85, reps: 6),
            lastTime: SetValues(weight: 80, reps: 8),
            weightStep: 2.5
        )
        #expect(Array(suggestions.map(\.kind).prefix(2)) == [.lastTime, .previousSet])
        #expect(suggestions[2].values.weight == 87.5)
    }

    @Test func cardioOnlyCopiesValues() {
        let suggestions = QuickInputSuggestions.make(
            kind: .cardio,
            current: .empty,
            previousSet: nil,
            lastTime: SetValues(durationSeconds: 600),
            weightStep: 2.5
        )
        #expect(suggestions.map(\.kind) == [.lastTime])
    }

    @Test func weightedBodyweightIncreasesAddedWeight() {
        let suggestions = QuickInputSuggestions.make(
            kind: .weightedBodyweight,
            current: SetValues(reps: 6, addedWeight: 10),
            previousSet: nil,
            lastTime: nil,
            weightStep: 2.5
        )
        #expect(suggestions.first?.values.addedWeight == 12.5)
    }

    @Test func fillingKeepsEnteredValuesAndRIR() {
        let entered = SetValues(reps: 10, rir: 1)
        let filled = entered.filled(from: SetValues(weight: 80, reps: 8, rir: 3))
        #expect(filled == SetValues(weight: 80, reps: 10, rir: 1))
    }
}

struct TextSearchTests {
    @Test(arguments: ["bankdr", "BANKDRÜCKEN", "drucken bank", "Bankdrucken"])
    func findsIgnoringCaseUmlautsAndOrder(query: String) {
        #expect(TextSearch.matches("Bankdrücken", query: query))
    }

    @Test func requiresAllWords() {
        #expect(!TextSearch.matches("Bankdrücken", query: "bank curl"))
        #expect(TextSearch.matches("Bankdrücken", query: "  "))
    }

    @Test func foldsEszett() {
        #expect(TextSearch.matches("Fußpresse", query: "fussp"))
    }
}

struct BuiltInExerciseCatalogTests {
    @Test func namesAreUniqueAndValid() {
        let names = BuiltInExerciseCatalog.all.map { TextSearch.normalized($0.trimmedName) }
        #expect(Set(names).count == names.count)
        #expect(BuiltInExerciseCatalog.all.allSatisfy { $0.isValid })
    }

    @Test func strengthExercisesHavePrimaryMuscles() {
        let strength = BuiltInExerciseCatalog.all.filter { $0.kind != .cardio }
        #expect(strength.allSatisfy { !$0.primaryMuscles.isEmpty })
    }

    @Test func secondaryMusclesDoNotRepeatPrimaryOnes() {
        #expect(BuiltInExerciseCatalog.all.allSatisfy { $0.primaryMuscles.isDisjoint(with: $0.secondaryMuscles) })
    }
}

struct TrainingGoalsTests {
    @Test func storesAsJSONTextAndKeepsOrder() throws {
        let exercise = UUID()
        let bench = TrainingGoal(exerciseID: exercise, exerciseName: "Bankdrücken", metric: .load(reps: 1), target: 100,
                                 createdAt: Date(timeIntervalSince1970: 1_000))
        let lever = TrainingGoal(exerciseID: UUID(), exerciseName: "Front Lever", metric: .hold, target: 10,
                                 createdAt: Date(timeIntervalSince1970: 2_000))
        var goals = TrainingGoals([lever, bench])
        let restored = try #require(TrainingGoals(rawValue: goals.rawValue))
        #expect(restored == goals)
        #expect(goals.open.map(\.exerciseName) == ["Bankdrücken", "Front Lever"])
        #expect(goals.goals(for: exercise) == [bench])

        let first = goals.markAchieved(bench.id, at: Date(timeIntervalSince1970: 5_000))
        let second = goals.markAchieved(bench.id, at: Date(timeIntervalSince1970: 6_000))
        #expect(first)
        #expect(!second)
        #expect(goals.achieved.first?.achievedAt == Date(timeIntervalSince1970: 5_000))
        #expect(goals.open == [lever])

        goals.remove(lever.id)
        #expect(goals.items.count == 1)
        #expect(TrainingGoals(rawValue: "kaputt") == nil)
    }

    @Test func goalKindsFitTheExercise() {
        #expect(GoalMetric.options(for: .weightReps) == [.load(reps: 1)])
        #expect(GoalMetric.options(for: .weightedBodyweight) == [.load(reps: 1), .reps])
        #expect(GoalMetric.options(for: .duration) == [.hold])
        #expect(GoalMetric.options(for: .cardio).isEmpty)
    }
}

struct SideDifferenceTests {
    @Test func sameWeightComparesReps() throws {
        let difference = try #require(SideDifference.between(
            left: SetValues(weight: 20, reps: 10),
            right: SetValues(weight: 20, reps: 8),
            kind: .weightReps
        ))
        #expect(difference.measure == .reps)
        #expect(difference.weakerSide == .right)
        #expect(difference.gap == 2)
        #expect(abs(difference.percent - 20) < 0.0001)
        #expect(difference.isNotable)
    }

    @Test func differentWeightsCompareEstimatedStrength() throws {
        let difference = try #require(SideDifference.between(
            left: SetValues(weight: 20, reps: 10),
            right: SetValues(weight: 22, reps: 10),
            kind: .weightReps
        ))
        #expect(difference.measure == .strength)
        #expect(difference.weakerSide == .left)
        #expect(SideDifference.between(left: SetValues(reps: 8), right: SetValues(), kind: .bodyweight) == nil)
        #expect(SideDifference.between(left: SetValues(reps: 8), right: SetValues(reps: 8), kind: .bodyweight)?.weakerSide == nil)
    }

    @Test func sessionSumsEachSide() throws {
        let sets = [
            LoggedSet(kind: .weightReps, side: .left, values: SetValues(weight: 20, reps: 10)),
            LoggedSet(kind: .weightReps, side: .right, values: SetValues(weight: 20, reps: 9)),
            LoggedSet(kind: .weightReps, side: .left, values: SetValues(weight: 20, reps: 10)),
            LoggedSet(kind: .weightReps, side: .right, values: SetValues(weight: 20, reps: 8)),
            LoggedSet(kind: .weightReps, type: .warmup, side: .right, values: SetValues(weight: 10, reps: 1)),
        ]
        let difference = try #require(SideDifference.session(sets))
        #expect(difference.measure == .volume)
        #expect(difference.left == 400)
        #expect(difference.right == 340)
        #expect(difference.weakerSide == .right)
        #expect(SideDifference.session([LoggedSet(kind: .weightReps, values: SetValues(weight: 20, reps: 10))]) == nil)
    }
}

struct ExerciseGuideTests {
    @Test func everyBuiltInExerciseHasCues() {
        let missing = BuiltInExerciseCatalog.all.filter { ExerciseGuide.cues(for: $0.name) == nil }.map { $0.name }
        #expect(missing.isEmpty)
    }

    @Test func libraryIsLargeAndCoversCalisthenics() {
        #expect(BuiltInExerciseCatalog.all.count >= 200)
        let bodyweight = BuiltInExerciseCatalog.all.filter { $0.kind.usesBodyweight || $0.kind == .duration }
        #expect(bodyweight.count >= 60)
    }

    @Test func cuesMatchIgnoringCaseAndSpaces() {
        #expect(ExerciseGuide.cues(for: " bankdrücken ") == ExerciseGuide.cues(for: "Bankdrücken"))
        #expect(ExerciseGuide.cues(for: "Meine eigene Übung") == nil)
    }
}

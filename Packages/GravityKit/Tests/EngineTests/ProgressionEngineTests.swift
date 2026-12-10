import Domain
import ProgressionEngine
import Testing

struct ProgressionEngineTests {
    private let range = RepRange(lower: 8, upper: 12)!
    private let advisor = OverloadAdvisor()

    private func sets(_ weight: Double, _ reps: [Int], rir: Int? = 2) -> [WorkingSetResult] {
        reps.map { WorkingSetResult(weight: weight, reps: $0, rir: rir) }
    }

    @Test func increasesWeightAtTopOfRange() {
        let suggestion = advisor.suggest(sessions: [sets(80, [12, 12, 12])], repRange: range, targetRIR: 1, weightStep: 2.5)
        #expect(suggestion == .increaseWeight(weight: 82.5, reps: 8))
    }

    @Test func addsARepInsideRange() {
        let suggestion = advisor.suggest(sessions: [sets(80, [10, 9, 9])], repRange: range, targetRIR: 1, weightStep: 2.5)
        #expect(suggestion == .addRep(weight: 80, reps: 10))
        // Oben angekommen, aber RIR unter Ziel: kein Gewichtssprung.
        let hard = advisor.suggest(sessions: [sets(80, [12, 12], rir: 0)], repRange: range, targetRIR: 1, weightStep: 2.5)
        #expect(hard == .addRep(weight: 80, reps: 12))
    }

    @Test func holdsThenDecreasesAfterTwoMisses() {
        let miss = sets(80, [7, 6])
        #expect(advisor.suggest(sessions: [miss], repRange: range, targetRIR: 1, weightStep: 2.5) == .hold(weight: 80, reps: 8))
        #expect(advisor.suggest(sessions: [miss, miss], repRange: range, targetRIR: 1, weightStep: 2.5) == .decreaseWeight(weight: 77.5, reps: 8))
    }

    @Test func withoutRIRDecidesOnRepsOnly() {
        let suggestion = advisor.suggest(sessions: [sets(80, [12, 12], rir: nil)], repRange: range, targetRIR: 2, weightStep: 2.5)
        #expect(suggestion == .increaseWeight(weight: 82.5, reps: 8))
    }

    @Test func plateCalculatorLoadsBothSides() {
        let calculator = PlateCalculator(barWeight: 20, inventory: PlateStock.standard)
        let load = calculator.load(for: 102.5)
        #expect(load.platesPerSide == [25, 15, 1.25])
        #expect(load.total == 102.5)
        #expect(calculator.load(for: 15).total == 20)
        #expect(calculator.nearestWeight(to: 101) == 100)
        let limited = PlateCalculator(barWeight: 20, inventory: [PlateStock(weight: 20, pairs: 1), PlateStock(weight: 10, pairs: 3)])
        #expect(limited.load(for: 140).platesPerSide == [20, 10, 10, 10])
    }

    @Test func warmupHasAtMostTwoSets() {
        let calculator = WarmupCalculator()
        let barbell = calculator.sets(workingWeight: 100, scheme: calculator.scheme(for: .heavyCompound), plates: PlateCalculator())
        #expect(barbell == [WarmupSet(weight: 50, reps: 8), WarmupSet(weight: 75, reps: 4)])
        let isolation = calculator.sets(workingWeight: 45, scheme: calculator.scheme(for: .isolation), weightStep: 5)
        #expect(isolation == [WarmupSet(weight: 25, reps: 8)])
        // Zu leicht für eine eigene Stufe: kein Aufwärmsatz.
        #expect(calculator.sets(workingWeight: 2.5, scheme: .oneSet, weightStep: 2.5).isEmpty)
    }

    @Test func calibrationConvergesToTargetZone() {
        let calibration = Calibration()
        #expect(calibration.next(after: WorkingSetResult(weight: 40, reps: 9, rir: 2), weightStep: 2.5) == .done(startWeight: 40))
        guard case .tryWeight(let heavier) = calibration.next(after: WorkingSetResult(weight: 20, reps: 10, rir: 4), weightStep: 2.5) else {
            Issue.record("Erwartet: weiterer Test-Satz")
            return
        }
        #expect(heavier > 20)
        guard case .tryWeight(let lighter) = calibration.next(after: WorkingSetResult(weight: 60, reps: 5, rir: 0), weightStep: 2.5) else {
            Issue.record("Erwartet: weiterer Test-Satz")
            return
        }
        #expect(lighter < 60)
        let start = calibration.startWeight(
            knownWeight: 80,
            known: .identity,
            target: VariantConversion(factor: 0.8),
            weightStep: 5
        )
        #expect(start == 100)
    }

    @Test func smartRestDependsOnExerciseAndSetType() {
        let policy = SmartRestPolicy()
        let squat = ExerciseDemand.classify(kind: .weightReps, equipment: .barbell, primaryMuscles: [.quads, .glutes])
        let curl = ExerciseDemand.classify(kind: .weightReps, equipment: .dumbbell, primaryMuscles: [.biceps])
        #expect(squat == .heavyCompound)
        #expect(curl == .isolation)
        #expect(policy.restSeconds(after: .working, demand: squat, exerciseDefault: nil, continuesSuperset: false) == 180)
        #expect(policy.restSeconds(after: .working, demand: curl, exerciseDefault: nil, continuesSuperset: false) == 90)
        #expect(policy.restSeconds(after: .warmup, demand: squat, exerciseDefault: 240, continuesSuperset: false) == 60)
        #expect(policy.restSeconds(after: .working, demand: curl, exerciseDefault: 75, continuesSuperset: false) == 75)
        #expect(policy.restSeconds(after: .working, demand: squat, exerciseDefault: nil, continuesSuperset: true) == nil)
    }

    @Test func hardSetsGetLongerRest() {
        let policy = SmartRestPolicy()
        let heavy = SetIntensity(reps: 5)
        // Schwere Grundübung mit 5 Wdh.: 30 s mehr, auch auf eine an der Übung hinterlegte Pause.
        #expect(policy.restSeconds(after: .working, demand: .heavyCompound, exerciseDefault: nil, continuesSuperset: false, intensity: heavy) == 210)
        #expect(policy.restSeconds(after: .working, demand: .compound, exerciseDefault: 150, continuesSuperset: false, intensity: heavy) == 180)
        // Isolation mit wenigen Wdh. bleibt, bis zum Versagen aber mehr.
        #expect(policy.restSeconds(after: .working, demand: .isolation, exerciseDefault: nil, continuesSuperset: false, intensity: heavy) == 90)
        #expect(policy.restSeconds(after: .failure, demand: .isolation, exerciseDefault: nil, continuesSuperset: false) == 120)
        #expect(policy.restSeconds(
            after: .working, demand: .isolation, exerciseDefault: nil, continuesSuperset: false, intensity: SetIntensity(reps: 12, rir: 0)
        ) == 120)
        // Normale Sätze und fest im Plan eingestellte Pausen bleiben unverändert.
        #expect(policy.restSeconds(
            after: .working, demand: .heavyCompound, exerciseDefault: nil, continuesSuperset: false, intensity: SetIntensity(reps: 8)
        ) == 180)
        #expect(policy.restSeconds(
            after: .working, demand: .heavyCompound, exerciseDefault: 120, continuesSuperset: false, intensity: heavy, isFixed: true
        ) == 120)
    }

    @Test func deloadReasons() {
        let advisor = DeloadAdvisor()
        let stagnant: [Double] = [100, 102, 101, 100, 102]
        let improving: [Double] = [100, 101, 102, 103]
        #expect(advisor.reasons(oneRepMaxHistory: [stagnant, improving], weeklyRIR: [], isPlannedDeloadWeek: false).isEmpty)
        #expect(
            advisor.reasons(oneRepMaxHistory: [stagnant, stagnant], weeklyRIR: [], isPlannedDeloadWeek: true)
                == [.plannedDeloadWeek, .stagnatingStrength(exerciseCount: 2)]
        )
        let hard = Array(repeating: (rir: 0, target: 2), count: 6)
        #expect(advisor.reasons(oneRepMaxHistory: [], weeklyRIR: hard, isPlannedDeloadWeek: false) == [.lowRIR(averageBelowTarget: 2)])
    }
}

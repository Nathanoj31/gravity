import Domain
import Foundation
import ProgressionEngine
import StrengthEngine
import Testing

/// Skill-Stufen aus dem Verlauf (CA-01).
struct SkillProgressTests {
    private let day = Date(timeIntervalSince1970: 1_764_756_000)

    private let skill = Skill(id: "fl", name: "Front Lever", category: .pull, stages: [
        SkillStage(id: "fl.tuck", goal: .hold(15), exercise: ExerciseDraft(name: "Tuck", kind: .duration)),
        SkillStage(id: "fl.adv", goal: .hold(12), exercise: ExerciseDraft(name: "Adv", kind: .duration)),
        SkillStage(id: "fl.full", goal: .hold(5), exercise: ExerciseDraft(name: "Full", kind: .duration)),
    ])

    private func holds(_ seconds: [Double], offsetDays: Int = 0, quality: RepQuality = .clean) -> ExerciseSession {
        ExerciseSession(
            date: day.addingTimeInterval(Double(offsetDays) * 86_400),
            sets: seconds.map {
                LoggedSet(kind: .duration, values: SetValues(durationSeconds: $0), technique: SetTechnique(quality: quality))
            }
        )
    }

    @Test func stageIsAchievedWithEnoughGoodSets() {
        let progress = SkillEvaluator.evaluate(skill, sessions: [
            "fl.tuck": [holds([15, 14, 12]), holds([16, 15, 15], offsetDays: 3)],
            "fl.adv": [holds([8, 6], offsetDays: 3)],
        ])
        #expect(progress.stages[0].state == .achieved(day.addingTimeInterval(3 * 86_400)))
        #expect(progress.stages[1].state == .current)
        #expect(progress.stages[2].state == .locked)
        #expect(progress.currentIndex == 1)
        #expect(progress.stages[1].bestValues == [8, 6])
        #expect(abs(progress.stages[1].progress - (8.0 / 12 + 6.0 / 12) / 3) < 0.0001)
        #expect(progress.isStarted)
    }

    @Test func laterStageUnlocksEarlierOnes() {
        let progress = SkillEvaluator.evaluate(skill, sessions: ["fl.adv": [holds([12, 12, 13])]])
        #expect(progress.stages[0].state == .achieved(day))
        #expect(progress.stages[1].state.isAchieved)
        #expect(progress.currentIndex == 2)
    }

    @Test func trainingLaterStageMarksEarlierOnesDone() {
        // Nie geloggter Tuck, Advanced mit 7 s (über der Hälfte von 12 s) → Tuck gilt als geschafft.
        let progress = SkillEvaluator.evaluate(skill, sessions: ["fl.adv": [holds([7, 5], offsetDays: 2)]])
        #expect(progress.stages[0].state == .achieved(day.addingTimeInterval(2 * 86_400)))
        #expect(progress.stages[1].state == .current)
        #expect(progress.stages[2].state == .locked)
    }

    @Test func shortAttemptAtLaterStageDoesNotCount() {
        // 2 s Full Lever (Ziel 5 s) sind nur ein Versuch: Tuck bleibt aktuell.
        let progress = SkillEvaluator.evaluate(skill, sessions: [
            "fl.tuck": [holds([10, 8])],
            "fl.full": [holds([2])],
        ])
        #expect(progress.stages[0].state == .current)
        #expect(progress.achievedCount == 0)
    }

    @Test func workingOnFullStageMarksAllEarlierDone() {
        let progress = SkillEvaluator.evaluate(skill, sessions: ["fl.full": [holds([3])]])
        #expect(progress.achievedCount == 2)
        #expect(progress.currentIndex == 2)
    }

    @Test func kippingAndBandDoNotCount() {
        var banded = holds([20, 20, 20])
        for index in banded.sets.indices {
            banded.sets[index].values.assistWeight = 15
        }
        let progress = SkillEvaluator.evaluate(skill, sessions: ["fl.tuck": [holds([20, 20, 20], quality: .kipping), banded]])
        #expect(progress.stages[0].state == .current)
        #expect(progress.achievedCount == 0)
    }

    @Test func recentlyAchievedLooksBackTwoWeeks() {
        let progress = SkillEvaluator.evaluate(skill, sessions: ["fl.tuck": [holds([15, 15, 15])]])
        #expect(progress.recentlyAchieved(now: day.addingTimeInterval(86_400))?.id == "fl.tuck")
        #expect(progress.recentlyAchieved(now: day.addingTimeInterval(30 * 86_400)) == nil)
    }
}

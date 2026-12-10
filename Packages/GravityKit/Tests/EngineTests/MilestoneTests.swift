import Domain
import Foundation
import InsightsEngine
import Testing

struct MilestoneTests {
    private let calendar = Calendar.gravity
    /// Montag, 1. Dezember 2025, 18 Uhr.
    private let monday = Date(timeIntervalSince1970: 1_764_608_400)

    private func day(_ offset: Int) -> Date {
        monday.addingTimeInterval(Double(offset) * 86_400)
    }

    private func digest(_ offset: Int, volume: Double = 1_000, records: Int = 0) -> WorkoutDigest {
        WorkoutDigest(startedAt: day(offset), duration: 3_600, volume: volume, workingSets: 15, personalRecords: records)
    }

    private func milestone(_ id: String, _ input: MilestoneInput) throws -> Milestone {
        let definition = try #require(MilestoneCatalog.definition(withID: id))
        return try #require(MilestoneEvaluator(calendar: calendar).evaluate(input, catalog: [definition]).first)
    }

    @Test func catalogIDsAreUnique() {
        let ids = MilestoneCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func trainingCountIsReachedOnTheNthTraining() throws {
        let digests = (0..<12).map { digest($0) }
        let ten = try milestone("trainings.10", MilestoneInput(digests: digests.shuffled(), weeklyTarget: 3))
        #expect(ten.achievedAt == day(9))
        let fifty = try milestone("trainings.50", MilestoneInput(digests: digests, weeklyTarget: 3))
        #expect(fifty.achievedAt == nil)
        #expect(fifty.current == 12)
        #expect(abs(fifty.progress - 0.24) < 1e-9)
    }

    @Test func weekVolumeCountsOneCalendarWeek() throws {
        // Woche 1: 4 t + 4 t, Woche 2: 6 t + 5 t → erst in Woche 2 über 10 t.
        let digests = [
            digest(0, volume: 4_000), digest(2, volume: 4_000),
            digest(7, volume: 6_000), digest(9, volume: 5_000),
        ]
        let input = MilestoneInput(digests: digests, weeklyTarget: 2)
        #expect(try milestone("volume.week.5", input).achievedAt == day(2))
        #expect(try milestone("volume.week.10", input).achievedAt == day(9))
        let twenty = try milestone("volume.week.20", input)
        #expect(twenty.achievedAt == nil)
        #expect(twenty.current == 11_000)
    }

    @Test func streakNeedsConsecutiveWeeksWithReachedGoal() throws {
        // Ziel 2 Tage: Wochen 0–3 erreicht (zwei Einheiten am selben Tag zählen als ein Tag in Woche 2).
        var digests: [WorkoutDigest] = []
        for week in 0..<4 {
            digests.append(digest(week * 7))
            digests.append(digest(week * 7 + 2))
        }
        digests.append(digest(14))
        let input = MilestoneInput(digests: digests, weeklyTarget: 2)
        #expect(try milestone("streak.1", input).achievedAt == day(2))
        #expect(try milestone("streak.4", input).achievedAt == day(23))
        #expect(try milestone("streak.8", input).current == 4)

        // Woche 1 verpasst: Serie beginnt neu.
        let broken = digests.filter { !(7..<14).contains(calendar.dateComponents([.day], from: monday, to: $0.startedAt).day ?? 0) }
        #expect(try milestone("streak.4", MilestoneInput(digests: broken, weeklyTarget: 2)).current == 2)
    }

    @Test func recordsAndSkillsAreCounted() throws {
        let input = MilestoneInput(
            digests: [digest(0, records: 4), digest(1, records: 7)],
            weeklyTarget: 3,
            firstSkillReps: ["muscleup.full": day(5)],
            skillStageDates: [day(3), day(1), day(4), day(2), day(6)],
            completedSkillDates: [day(6)]
        )
        #expect(try milestone("records.10", input).achievedAt == day(1))
        #expect(try milestone("skill.first.muscleup.full", input).achievedAt == day(5))
        #expect(try milestone("skill.first.planche.full", input).achievedAt == nil)
        #expect(try milestone("skill.stages.5", input).achievedAt == day(6))
        #expect(try milestone("skill.complete.1", input).achievedAt == day(6))
    }

    @Test func recentMilestoneIsNewForAWeek() throws {
        let first = try milestone("trainings.1", MilestoneInput(digests: [digest(0)], weeklyTarget: 3))
        #expect(first.isRecent(now: day(3)))
        #expect(!first.isRecent(now: day(8)))
    }
}

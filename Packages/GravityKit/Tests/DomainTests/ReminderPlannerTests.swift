import Domain
import Foundation
import Testing

struct ReminderPlannerTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }()

    /// Mittwoch, 9. Dezember 2026 (GtG-Tag), zu dieser Uhrzeit.
    private func wednesday(_ hour: Int, _ minute: Int = 0) -> Date {
        Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute)) ?? .now
    }

    private func planner(
        log: ReminderLog = ReminderLog(),
        context: ReminderContext = ReminderContext(),
        settings: ReminderSettings = ReminderSettings()
    ) -> ReminderPlanner {
        ReminderPlanner(settings: settings, log: log, context: context, calendar: Self.calendar)
    }

    private func todaysKinds(_ plan: [PlannedReminder], now: Date) -> [ReminderKind] {
        plan.filter { Self.calendar.isDate($0.fireDate, inSameDayAs: now) }.map(\.kind)
    }

    @Test func standardsMatchJonathansList() {
        let settings = ReminderSettings()
        #expect(settings[.handstand].times == [ReminderTime(22, 45)])
        #expect(settings[.gtg].times.count == 4)
        #expect(settings[.gtg].weekdays == [4, 6, 1])
        #expect(settings[.creatine].times == [ReminderTime(9)])
        #expect(settings[.phoneAway].times == [ReminderTime(23, 30)])
        #expect(settings[.saturdaySession].weekdays == [7])
        #expect(settings.all.allSatisfy { $0.isEnabled })
    }

    @Test func plansOnlyOpenRemindersOfToday() {
        let now = wednesday(8)
        let today = todaysKinds(planner().plan(now: now), now: now)
        // Kein Protein ohne Health, keine Samstagseinheit am Mittwoch, kein Max-Test ohne Test.
        #expect(today == [.creatine, .gtg, .gtg, .gtg, .gtg, .handstand, .phoneAway])
    }

    @Test func loggedActivityCancelsTodayButNotTomorrow() {
        let now = wednesday(12)
        var log = ReminderLog()
        log.record(.handstand, at: wednesday(11))
        log.record(.creatine, at: wednesday(9, 5))
        let plan = planner(log: log).plan(now: now)
        #expect(!todaysKinds(plan, now: now).contains(.handstand))
        let tomorrow = Self.calendar.date(byAdding: .day, value: 1, to: now) ?? now
        #expect(plan.contains { $0.kind == .handstand && Self.calendar.isDate($0.fireDate, inSameDayAs: tomorrow) })
    }

    @Test func gtgSetCancelsOnlyTheNextSlot() {
        var log = ReminderLog()
        log.record(.gtg, at: wednesday(11))
        let now = wednesday(11, 5)
        let gtg = planner(log: log).plan(now: now).filter { $0.kind == .gtg && Self.calendar.isDate($0.fireDate, inSameDayAs: now) }
        #expect(gtg.map { Self.calendar.component(.hour, from: $0.fireDate) } == [16, 19])
    }

    @Test func undoneGtGSetReopensItsSlot() {
        var log = ReminderLog()
        log.record(.gtg, at: wednesday(9))
        log.record(.gtg, at: wednesday(11))
        let now = wednesday(11, 5)
        #expect(planner(log: log).today(now: now).filter { $0.kind == .gtg }.map(\.isDone) == [true, true, false, false])
        log.removeLast(.gtg, on: now, calendar: Self.calendar)
        #expect(planner(log: log).today(now: now).filter { $0.kind == .gtg }.map(\.isDone) == [true, false, false, false])
    }

    @Test func realGtGSetsWinOverStaleLog() {
        var log = ReminderLog()
        for hour in [8, 9, 9, 9, 9, 9] { log.record(.gtg, at: wednesday(hour)) }
        let now = wednesday(11)
        var context = ReminderContext(gtgDailyTarget: 5)
        let fromLog = planner(log: log, context: context).today(now: now).filter { $0.kind == .gtg }.map(\.isDone)
        #expect(fromLog == [true, true, true, true])
        // Zähler steht auf 0: kein Punkt abgehakt, obwohl das Log noch Einträge hat.
        context.gtgSets = GtGDaySets(day: Self.calendar.startOfDay(for: now), times: [])
        let openNow = planner(log: log, context: context).today(now: now).filter { $0.kind == .gtg }.map(\.isDone)
        #expect(openNow == [false, false, false, false])
    }

    @Test func gtgDailyTargetCancelsAllRemaining() {
        var log = ReminderLog()
        for hour in [8, 9, 10] { log.record(.gtg, at: wednesday(hour)) }
        let now = wednesday(10, 30)
        let plan = planner(log: log, context: ReminderContext(gtgDailyTarget: 3)).plan(now: now)
        #expect(!todaysKinds(plan, now: now).contains(.gtg))
        #expect(planner(log: log, context: ReminderContext(gtgDailyTarget: 3)).isDone(.gtg, on: now, now: now))
    }

    @Test func proteinOnlyWhenBehind() {
        let now = wednesday(12)
        let behind = planner(context: ReminderContext(protein: ProteinStatus(grams: 60, goal: 115))).plan(now: now)
        #expect(behind.contains { $0.kind == .protein })
        let enough = planner(context: ReminderContext(protein: ProteinStatus(grams: 90, goal: 115))).plan(now: now)
        #expect(!enough.contains { $0.kind == .protein })
    }

    @Test func overdueMaxTestComesTodayOrTomorrow() {
        let due = wednesday(0).addingTimeInterval(-7 * 86_400)
        let morning = planner(context: ReminderContext(maxTestDue: due)).plan(now: wednesday(8)).filter { $0.kind == .maxTest }
        #expect(morning.count == 1)
        #expect(Self.calendar.component(.hour, from: morning[0].fireDate) == 10)
        #expect(Self.calendar.isDate(morning[0].fireDate, inSameDayAs: wednesday(8)))
        let evening = planner(context: ReminderContext(maxTestDue: due)).plan(now: wednesday(18)).filter { $0.kind == .maxTest }
        #expect(evening.count == 1)
        #expect(!Self.calendar.isDate(evening[0].fireDate, inSameDayAs: wednesday(18)))
    }

    @Test func disabledRemindersAreNeitherPlannedNorShown() {
        var settings = ReminderSettings()
        settings[.phoneAway].isEnabled = false
        let planner = planner(settings: settings)
        #expect(!planner.plan(now: wednesday(8)).contains { $0.kind == .phoneAway })
        #expect(!planner.today(now: wednesday(8)).contains { $0.kind == .phoneAway })
    }

    @Test func handstandTitleShowsStreak() {
        var log = ReminderLog()
        for day in 1...3 { log.record(.handstand, at: wednesday(22).addingTimeInterval(Double(-day) * 86_400)) }
        let reminder = planner(log: log).plan(now: wednesday(12)).first { $0.kind == .handstand }
        #expect(reminder?.title.contains("3") == true)
    }

    @Test func onlyGtGKeepsSeveralTimes() {
        var setting = ReminderSetting.standard(for: .handstand)
        setting.setTimes([ReminderTime(21), ReminderTime(20)])
        #expect(setting.times == [ReminderTime(20)])
        var gtg = ReminderSetting.standard(for: .gtg)
        gtg.setTimes([ReminderTime(13), ReminderTime(10), ReminderTime(13)])
        #expect(gtg.times == [ReminderTime(10), ReminderTime(13)])
    }

    @Test func todayItemsMarkDoneEntries() {
        var log = ReminderLog()
        log.record(.creatine, at: wednesday(9, 12))
        let items = planner(log: log).today(now: wednesday(18))
        #expect(items.first { $0.kind == .creatine }?.isDone == true)
        #expect(items.first { $0.kind == .handstand }?.isDone == false)
        let times = items.map { $0.time }
        #expect(times == times.sorted())
    }

    @Test func gymHoursComeTheEveningBefore() throws {
        let now = wednesday(8)
        // Freitag, 11.12.: Push geplant, Gym nur bis 14:00.
        let friday = try #require(Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: 11)))
        var context = ReminderContext()
        context.gymShortDays = [GymShortDay(day: friday, closesAt: 14 * 60, workoutName: "Push", typicalMinutes: 90)]
        let hints = planner(context: context).plan(now: now).filter { $0.kind == .gymHours }
        #expect(hints.count == 1)
        let hint = try #require(hints.first)
        // Donnerstag 20:00.
        #expect(Self.calendar.component(.day, from: hint.fireDate) == 10)
        #expect(Self.calendar.component(.hour, from: hint.fireDate) == 20)
        #expect(hint.title == "Morgen schließt das Gym um 14:00")
        #expect(hint.body == "Push ist geplant. Fang am besten bis 12:30 an.")
    }

    @Test func gymClosedAllDay() throws {
        let thursday = try #require(Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: 10)))
        var context = ReminderContext()
        context.gymShortDays = [GymShortDay(day: thursday, closesAt: nil, workoutName: nil)]
        let hint = planner(context: context).plan(now: wednesday(8)).first { $0.kind == .gymHours }
        #expect(hint?.title == "Morgen ist das Gym geschlossen")
    }

    // MARK: - Nach dem Aufwachen (Variante 6A)

    private func wakeSettings(offset: Int = 30, latest: ReminderTime = ReminderTime(10)) -> ReminderSettings {
        var settings = ReminderSettings()
        var creatine = settings[.creatine]
        creatine.wakeAnchor = WakeAnchor(offsetMinutes: offset, latest: latest)
        settings[.creatine] = creatine
        return settings
    }

    private func creatineTime(_ planner: ReminderPlanner, now: Date) -> Date? {
        planner.plan(now: now).first { $0.kind == .creatine && Self.calendar.isDate($0.fireDate, inSameDayAs: now) }?.fireDate
    }

    @Test func withoutWakeUpTheLatestTimeApplies() {
        let now = wednesday(6)
        #expect(creatineTime(planner(settings: wakeSettings()), now: now) == wednesday(10))
    }

    @Test func reminderComesAfterWakingUp() {
        var context = ReminderContext()
        context.wake = WakeEvent(wokeAt: wednesday(7, 12), noticedAt: wednesday(7, 14))
        let now = wednesday(7, 15)
        #expect(creatineTime(planner(context: context, settings: wakeSettings()), now: now) == wednesday(7, 42))
    }

    @Test func lateSleepDataFiresOnceShortlyAfterNoticing() {
        var context = ReminderContext()
        // Aufgewacht 7:00, das iPhone erfährt es erst um 8:10 (gesperrt).
        context.wake = WakeEvent(wokeAt: wednesday(7), noticedAt: wednesday(8, 10))
        let time = creatineTime(planner(context: context, settings: wakeSettings()), now: wednesday(8, 10))
        #expect(time == wednesday(8, 11))
        // Späteres Neuplanen plant sie nicht noch einmal.
        #expect(creatineTime(planner(context: context, settings: wakeSettings()), now: wednesday(8, 12)) == nil)
    }

    @Test func latestTimeCapsTheWakeReminder() {
        var context = ReminderContext()
        context.wake = WakeEvent(wokeAt: wednesday(9, 50), noticedAt: wednesday(9, 51))
        #expect(creatineTime(planner(context: context, settings: wakeSettings()), now: wednesday(9, 52)) == wednesday(10))
    }

    @Test func tomorrowUsesTheLatestTimeUntilWakingUp() {
        var context = ReminderContext()
        context.wake = WakeEvent(wokeAt: wednesday(7), noticedAt: wednesday(7))
        let tomorrow = Self.calendar.date(byAdding: .day, value: 1, to: wednesday(10)) ?? .now
        let plan = planner(context: context, settings: wakeSettings()).plan(now: wednesday(12))
        #expect(plan.contains { $0.kind == .creatine && $0.fireDate == tomorrow })
    }

    @Test func wakeAnchorIsIgnoredForEveningReminders() {
        var settings = ReminderSettings()
        var phone = settings[.phoneAway]
        phone.wakeAnchor = WakeAnchor()
        settings[.phoneAway] = phone
        #expect(!settings[.phoneAway].usesWakeAnchor)
        #expect(planner(settings: settings).times(of: .phoneAway, on: wednesday(12)) == [wednesday(23, 30)])
    }
}

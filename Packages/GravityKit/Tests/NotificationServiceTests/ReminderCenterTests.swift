import Domain
import Foundation
import NotificationService
import Testing

@MainActor
struct ReminderCenterTests {
    private let now: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 8)) ?? .now
    }()

    private func makeCenter(store: InMemoryReminderStore = InMemoryReminderStore()) -> (ReminderCenter, PreviewReminderNotifier) {
        let notifier = PreviewReminderNotifier()
        let fixedNow = now
        return (ReminderCenter(store: store, notifier: notifier, now: { fixedNow }), notifier)
    }

    @Test func checkingCreatineRemovesTodaysReminderAndSavesLog() async {
        let store = InMemoryReminderStore()
        let (center, notifier) = makeCenter(store: store)
        await center.refresh()
        #expect(notifier.scheduled.contains { $0.kind == .creatine && Calendar.current.isDate($0.fireDate, inSameDayAs: now) })

        center.toggleCheck(.creatine)
        await center.refresh()
        #expect(!notifier.scheduled.contains { $0.kind == .creatine && Calendar.current.isDate($0.fireDate, inSameDayAs: now) })
        #expect(store.log.isLogged(.creatine, on: now, calendar: .current))
        #expect(center.isDoneToday(.creatine))

        center.toggleCheck(.creatine)
        #expect(!center.isDoneToday(.creatine))
    }

    @Test func checkActionFromNotificationLogsAndClearsSnooze() async {
        let (center, notifier) = makeCenter()
        let shouldStart = await center.handleAction(ReminderNotification.checkAction, kind: .phoneAway)
        #expect(!shouldStart)
        #expect(center.isDoneToday(.phoneAway))
        #expect(notifier.clearedSnoozes.contains(.phoneAway))
    }

    @Test func startActionAsksTheAppToStart() async {
        let (center, _) = makeCenter()
        #expect(await center.handleAction(ReminderNotification.startAction, kind: .maxTest))
    }

    @Test func settingsArePersisted() {
        let store = InMemoryReminderStore()
        let (center, _) = makeCenter(store: store)
        center.setEnabled(false, for: .handstand)
        #expect(!store.settings[.handstand].isEnabled)
        #expect(!center.setting(.handstand).isEnabled)
    }
}

import Domain
import Foundation
import Observation

/// Steuert die lokalen Erinnerungen: Einstellungen, „heute erledigt“ und das Planen der Mitteilungen.
///
/// Andere Bereiche melden Einträge über `ReminderActivityLogging` (Zuhause-Einheit, GtG-Satz). Creatin und
/// „Handy weg“ werden hier abgehakt (Home-Tagesleiste, Knopf in der Mitteilung). Nach jeder Änderung plant
/// das Center die Mitteilungen der nächsten Tage neu. Was es von außen braucht (GtG-Tagesziel, Protein,
/// fälliger Max-Test), liefert der AppContainer über die Closures.
@MainActor
@Observable
public final class ReminderCenter: ReminderActivityLogging {
    public private(set) var settings: ReminderSettings
    public private(set) var log: ReminderLog
    /// Zuletzt verwendete Angaben von außen; bleibt zwischen zwei `refresh()` stehen.
    public private(set) var context = ReminderContext()

    /// GtG-Sätze pro Tag (GtG-Einstellungen).
    @ObservationIgnored public var gtgDailyTarget: @MainActor () -> Int = { 5 }
    /// Echte GtG-Sätze eines Tages (GtG-Training in der Datenbank). Sie entscheiden, welche GtG-Punkte heute
    /// erledigt sind, damit „Dein Tag“ immer zum GtG-Zähler passt.
    @ObservationIgnored public var gtgSetTimes: @MainActor (Date) -> [Date]? = { _ in nil }
    /// Heutiger Protein-Stand aus Apple Health; `nil` ohne Health.
    @ObservationIgnored public var proteinToday: @MainActor () async -> ProteinStatus? = { nil }
    /// Fälliger Max-Test; `nil` ohne bisherigen Test.
    @ObservationIgnored public var maxTestDue: @MainActor () -> Date? = { nil }
    /// Was die gespeicherten Trainings heute schon erledigen (Handstand, Samstagseinheit).
    @ObservationIgnored public var completedToday: @MainActor () -> Set<ReminderKind> = { [] }
    /// Trainingstage der nächsten Tage, an denen das Gym früher schließt (Öffnungszeiten + Plan).
    @ObservationIgnored public var gymShortDays: @MainActor () async -> [GymShortDay] = { [] }
    /// Heutiges Aufwachen aus Apple Health; nur gefragt, wenn eine Erinnerung am Aufwachen hängt.
    @ObservationIgnored public var wakeUpToday: @MainActor () async -> Date? = { nil }

    private let store: any ReminderStoring
    private let notifier: any ReminderNotifying
    private let calendar: Calendar
    private let now: @MainActor () -> Date
    /// Seit dem letzten Planen erledigt: deren „Später“-Mitteilungen und zugestellte Banner verschwinden.
    @ObservationIgnored private var finishedSinceRefresh: Set<ReminderKind> = []
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    public init(
        store: any ReminderStoring = UserDefaultsReminderStore(),
        notifier: any ReminderNotifying = UserReminderNotifier(),
        calendar: Calendar = .current,
        now: @escaping @MainActor () -> Date = { .now }
    ) {
        self.store = store
        self.notifier = notifier
        self.calendar = calendar
        self.now = now
        settings = store.loadSettings()
        log = store.loadLog()
    }

    // MARK: - Lesen

    public func setting(_ kind: ReminderKind) -> ReminderSetting {
        settings[kind]
    }

    /// Termine von heute für die Tagesleiste auf Home.
    public func todayItems() -> [ReminderDayItem] {
        planner.today(now: now())
    }

    /// Geplante Uhrzeiten an diesem Tag, z. B. für die GtG-Tageslinie.
    public func times(of kind: ReminderKind, on day: Date) -> [Date] {
        planner.times(of: kind, on: day)
    }

    /// Ob die Sache heute schon erledigt ist (Einstellungen: Uhrzeit durchgestrichen, Variante 5B).
    public func isDoneToday(_ kind: ReminderKind) -> Bool {
        planner.isDone(kind, on: now(), now: now())
    }

    // MARK: - Ändern

    public func update(_ setting: ReminderSetting) {
        guard settings[setting.kind] != setting else { return }
        settings[setting.kind] = setting
        store.save(settings)
        scheduleRefresh()
    }

    public func setEnabled(_ isEnabled: Bool, for kind: ReminderKind) {
        var setting = settings[kind]
        setting.isEnabled = isEnabled
        update(setting)
    }

    /// Etwas wurde eingetragen: Die Erinnerung entfällt für heute (GtG: der nächste Termin).
    public func activityLogged(_ kind: ReminderKind, at date: Date) {
        log.record(kind, at: date)
        log.prune(now: now(), calendar: calendar)
        store.save(log)
        finishedSinceRefresh.insert(kind)
        scheduleRefresh()
    }

    /// Ein Eintrag wurde zurückgenommen (GtG „−1“): Der zugehörige Termin ist wieder offen.
    public func activityUndone(_ kind: ReminderKind, on date: Date) {
        guard log.isLogged(kind, on: date, calendar: calendar) else { return }
        log.removeLast(kind, on: date, calendar: calendar)
        store.save(log)
        scheduleRefresh()
    }

    /// Hakt Creatin bzw. „Handy weg“ für heute ab oder nimmt das Abhaken zurück.
    public func toggleCheck(_ kind: ReminderKind) {
        if log.isLogged(kind, on: now(), calendar: calendar) {
            log.removeEntries(kind, on: now(), calendar: calendar)
            store.save(log)
            scheduleRefresh()
        } else {
            activityLogged(kind, at: now())
        }
    }

    // MARK: - Mitteilungen

    /// Antwort auf einen Knopf der Mitteilung. Gibt `true` zurück, wenn die App etwas starten soll.
    @discardableResult
    public func handleAction(_ actionIdentifier: String, kind: ReminderKind) async -> Bool {
        switch actionIdentifier {
        case ReminderNotification.checkAction:
            activityLogged(kind, at: now())
            await refresh()
            return false
        case ReminderNotification.snoozeAction:
            let message = planner.text(for: kind, on: now(), now: now())
            notifier.snooze(kind, title: message.title, body: message.body, now: now())
            return false
        case ReminderNotification.startAction:
            return true
        default:
            return false
        }
    }

    /// Holt die Angaben von außen und plant alle Erinnerungen neu (App öffnen/schließen, nach Änderungen).
    public func refresh() async {
        refreshTask?.cancel()
        refreshTask = nil
        await performRefresh()
    }

    private func performRefresh() async {
        var context = ReminderContext(
            gtgDailyTarget: gtgDailyTarget(),
            protein: await proteinToday(),
            maxTestDue: maxTestDue(),
            completedToday: completedToday()
        )
        context.gymShortDays = await gymShortDays()
        context.wake = await currentWake()
        self.context = context
        let finished = finishedSinceRefresh
        finishedSinceRefresh = []
        await notifier.replace(with: planner.plan(now: now()), clearingSnoozes: finished)
    }

    /// Aufwachen von heute. Das erste Sehen wird gespeichert, damit eine verspätete Erinnerung nur einmal kommt.
    private func currentWake() async -> WakeEvent? {
        guard settings.all.contains(where: { $0.isEnabled && $0.usesWakeAnchor }) else { return nil }
        let date = now()
        let stored = store.loadWake().flatMap { calendar.isDate($0.wokeAt, inSameDayAs: date) ? $0 : nil }
        guard let wokeAt = await wakeUpToday() else { return stored }
        if let stored, abs(stored.wokeAt.timeIntervalSince(wokeAt)) < 60 { return stored }
        // Neues oder späteres Aufwachen (z. B. nach dem Wecker noch einmal eingeschlafen): neu merken.
        let event = WakeEvent(wokeAt: wokeAt, noticedAt: date)
        store.save(event)
        return event
    }

    /// Fasst schnelle Änderungen (z. B. mehrere Schalter) zu einem Neuplanen zusammen.
    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.performRefresh()
        }
    }

    private var planner: ReminderPlanner {
        var context = context
        let today = now()
        if let times = gtgSetTimes(today) {
            context.gtgSets = GtGDaySets(day: calendar.startOfDay(for: today), times: times)
        }
        return ReminderPlanner(settings: settings, log: log, context: context, calendar: calendar)
    }
}

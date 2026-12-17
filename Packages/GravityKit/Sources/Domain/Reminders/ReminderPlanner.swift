import Foundation

/// Heutiger Protein-Stand aus Apple Health.
public struct ProteinStatus: Hashable, Sendable {
    public let grams: Double
    public let goal: Double

    /// Unter diesem Anteil am Ziel kommt die Erinnerung (ca. 70 %).
    public static let reminderShare = NutritionGoals.proteinReminderShare

    public init(grams: Double, goal: Double) {
        self.grams = grams
        self.goal = goal
    }

    public var isBehind: Bool {
        goal > 0 && grams < goal * Self.reminderShare
    }
}

/// Ein Trainingstag, an dem das Gym früher schließt als sonst (oder ganz zu ist).
public struct GymShortDay: Hashable, Sendable {
    /// Tagesbeginn.
    public let day: Date
    /// Schluss in Minuten seit Mitternacht; `nil` = ganzer Tag geschlossen.
    public let closesAt: Int?
    /// Geplantes Training, z. B. „Push“; `nil`, wenn nur das Wochenziel den Tag als Gym-Tag kennt.
    public let workoutName: String?
    /// Übliche Trainingsdauer in Minuten, für „Fang am besten bis … an“.
    public let typicalMinutes: Int

    public init(day: Date, closesAt: Int?, workoutName: String?, typicalMinutes: Int = 75) {
        self.day = day
        self.closesAt = closesAt
        self.workoutName = workoutName
        self.typicalMinutes = typicalMinutes
    }

    /// „14:00“.
    public var closingText: String? {
        closesAt.map { String(format: "%d:%02d", $0 / 60, $0 % 60) }
    }

    /// Spätester sinnvoller Beginn: Schluss minus übliche Dauer, auf 15 Minuten abgerundet.
    public var latestStartText: String? {
        guard let closesAt else { return nil }
        let start = max(((closesAt - typicalMinutes) / 15) * 15, 0)
        return String(format: "%d:%02d", start / 60, start % 60)
    }
}

/// Angaben von außerhalb, die über „erledigt“ und den Text entscheiden.
public struct ReminderContext: Hashable, Sendable {
    /// GtG-Sätze pro Tag. Ist es erreicht, entfallen alle restlichen GtG-Erinnerungen des Tages.
    public var gtgDailyTarget: Int
    /// `nil` ohne Apple Health: Dann plant Gravity keine Protein-Erinnerung.
    public var protein: ProteinStatus?
    /// Fälliger Max-Test; `nil` ohne bisherigen Test.
    public var maxTestDue: Date?
    /// Heute schon in den Daten erledigt, z. B. eine gespeicherte Samstagseinheit (zusätzlich zum `ReminderLog`).
    public var completedToday: Set<ReminderKind>
    /// Die echten GtG-Sätze eines Tages aus der Datenbank. Gesetzt, zählen für diesen Tag nur sie statt der
    /// Einträge im `ReminderLog` (der kann nach „−1“ aus älteren Versionen zu viele haben).
    public var gtgSets: GtGDaySets?
    /// Trainingstage der nächsten Tage, an denen das Gym früher schließt (aus Plan und Öffnungszeiten).
    public var gymShortDays: [GymShortDay] = []
    /// Heutiges Aufwachen aus Apple Health, für Erinnerungen „nach dem Aufwachen“; `nil`, solange keins bekannt ist.
    public var wake: WakeEvent?

    public init(gtgDailyTarget: Int = 5, protein: ProteinStatus? = nil, maxTestDue: Date? = nil, completedToday: Set<ReminderKind> = []) {
        self.gtgDailyTarget = max(gtgDailyTarget, 1)
        self.protein = protein
        self.maxTestDue = maxTestDue
        self.completedToday = completedToday
    }
}

/// Aufwachen an einem Tag und wann Gravity davon erfahren hat.
///
/// `noticedAt` bleibt fest, sobald Gravity das Aufwachen einmal gesehen hat. Lag „Aufwachen + Abstand“
/// da schon in der Vergangenheit (Schlafdaten kamen spät an), kommt die Erinnerung kurz nach `noticedAt`,
/// und zwar nur einmal, auch wenn danach neu geplant wird.
public struct WakeEvent: Codable, Hashable, Sendable {
    public let wokeAt: Date
    public let noticedAt: Date

    public init(wokeAt: Date, noticedAt: Date) {
        self.wokeAt = wokeAt
        self.noticedAt = max(noticedAt, wokeAt)
    }

    /// Abstand zwischen „gesehen“ und der verspäteten Mitteilung.
    static let lateDelay: TimeInterval = 60
}

/// Zeitpunkte der GtG-Sätze an einem Tag.
public struct GtGDaySets: Hashable, Sendable {
    public let day: Date
    public let times: [Date]

    public init(day: Date, times: [Date]) {
        self.day = day
        self.times = times.sorted()
    }
}

/// Eine Mitteilung, die geplant werden soll.
public struct PlannedReminder: Hashable, Sendable {
    public let kind: ReminderKind
    public let fireDate: Date
    public let title: String
    public let body: String

    /// Eindeutig je Art und Zeitpunkt, z. B. `gravity.reminder.gtg.202612101300`.
    public var identifier: String {
        let stamp = Int(fireDate.timeIntervalSince1970 / 60)
        return "\(Self.identifierPrefix)\(kind.rawValue).\(stamp)"
    }

    public static let identifierPrefix = "gravity.reminder."
}

/// Ein Termin auf der heutigen Tagesleiste (Home, Variante 4E).
public struct ReminderDayItem: Identifiable, Hashable, Sendable {
    public let kind: ReminderKind
    public let time: Date
    public let isDone: Bool
    /// Fortschritt für die Anzeige, z. B. „3 von 5 Sätzen“ oder „64 von 115 g“.
    public let detail: String?

    public var id: String { "\(kind.rawValue)-\(Int(time.timeIntervalSince1970))" }
}

/// Entscheidet, welche Erinnerungen wann kommen. Reine Rechenlogik, ohne Mitteilungs-API.
///
/// Grundregel: Eine Erinnerung kommt nur, wenn die Sache an dem Tag noch nicht erledigt ist.
/// - Handstand, Samstagseinheit, Creatin, „Handy weg“: ein Eintrag heute streicht alle Termine von heute.
/// - GtG: ein Satz streicht den nächsten Termin danach; ist das Tagesziel erreicht, entfallen alle.
/// - Protein: nur heute geplant und nur, solange weniger als ca. 70 % des Ziels gegessen sind.
/// - Max-Test: am fälligen Tag (frühestens heute) zur eingestellten Uhrzeit.
public struct ReminderPlanner: Sendable {
    public let settings: ReminderSettings
    public let log: ReminderLog
    public let context: ReminderContext
    public let calendar: Calendar

    public init(settings: ReminderSettings, log: ReminderLog, context: ReminderContext, calendar: Calendar = .current) {
        self.settings = settings
        self.log = log
        self.context = context
        self.calendar = calendar
    }

    // MARK: - Planen

    /// Mitteilungen ab jetzt für die nächsten `days` Tage, früheste zuerst, höchstens `limit`
    /// (iOS hält nur 64 geplante Mitteilungen je App; Pause und Wochen-Rückblick brauchen auch Platz).
    public func plan(now: Date, days: Int = 7, limit: Int = 48) -> [PlannedReminder] {
        let today = calendar.startOfDay(for: now)
        var result: [PlannedReminder] = []
        for offset in 0..<max(days, 1) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            for setting in settings.all where setting.isEnabled {
                result += reminders(for: setting, on: day, now: now)
            }
        }
        return Array(result.sorted { $0.fireDate < $1.fireDate }.prefix(limit))
    }

    private func reminders(for setting: ReminderSetting, on day: Date, now: Date) -> [PlannedReminder] {
        slots(for: setting, on: day, now: now).compactMap { slot in
            guard slot.time > now, !slot.isDone else { return nil }
            let message = text(for: setting.kind, on: day, now: now)
            return PlannedReminder(kind: setting.kind, fireDate: slot.time, title: message.title, body: message.body)
        }
    }

    // MARK: - Heute

    /// Geplante Uhrzeiten einer Erinnerung an diesem Tag, unabhängig von „erledigt“ (z. B. GtG-Tageslinie im Widget).
    public func times(of kind: ReminderKind, on day: Date) -> [Date] {
        let setting = settings[kind]
        guard setting.isEnabled, setting.isScheduled(on: day, calendar: calendar) else { return [] }
        return fireTimes(setting, on: calendar.startOfDay(for: day))
    }

    /// Termine von heute für die Tagesleiste, nach Uhrzeit sortiert. Ausgeschaltete fehlen.
    public func today(now: Date) -> [ReminderDayItem] {
        let day = calendar.startOfDay(for: now)
        return settings.all
            .filter(\.isEnabled)
            .flatMap { setting in
                slots(for: setting, on: day, now: now).map { slot in
                    ReminderDayItem(kind: setting.kind, time: slot.time, isDone: slot.isDone, detail: detail(for: setting.kind, on: day))
                }
            }
            .sorted { $0.time < $1.time }
    }

    /// Ob die Sache an diesem Tag schon ganz erledigt ist (für „heute erledigt“ in den Einstellungen).
    public func isDone(_ kind: ReminderKind, on day: Date, now: Date) -> Bool {
        let slots = slots(for: settings[kind], on: calendar.startOfDay(for: day), now: now)
        return !slots.isEmpty && slots.allSatisfy(\.isDone)
    }

    // MARK: - Termine eines Tages

    private struct Slot {
        let time: Date
        let isDone: Bool
    }

    private func slots(for setting: ReminderSetting, on day: Date, now: Date) -> [Slot] {
        switch setting.kind {
        case .maxTest:
            return maxTestSlot(setting, on: day, now: now).map { [$0] } ?? []
        case .protein:
            // Nur heute: ob genug gegessen wurde, weiß Gravity erst am Tag selbst.
            guard calendar.isDate(day, inSameDayAs: now), let protein = context.protein,
                  let time = setting.times.first?.date(on: day, calendar: calendar) else { return [] }
            return [Slot(time: time, isDone: !protein.isBehind)]
        case .gtg:
            return gtgSlots(setting, on: day)
        case .gymHours:
            // Am Abend vorher (Variante 2B), damit man den Tag noch planen kann.
            guard gymShortDay(after: day) != nil, let time = setting.times.first?.date(on: day, calendar: calendar) else { return [] }
            return [Slot(time: time, isDone: false)]
        case .handstand, .saturdaySession, .creatine, .phoneAway:
            guard setting.isScheduled(on: day, calendar: calendar) else { return [] }
            let isDone = log.isLogged(setting.kind, on: day, calendar: calendar)
                || (calendar.isDate(day, inSameDayAs: now) && context.completedToday.contains(setting.kind))
            return fireTimes(setting, on: day).map { Slot(time: $0, isDone: isDone) }
        }
    }

    /// Uhrzeiten an diesem Tag; bei „nach dem Aufwachen“ Aufwachen + Abstand, höchstens die späteste Uhrzeit.
    ///
    /// Ohne bekanntes Aufwachen gilt die späteste Uhrzeit. Wird das Aufwachen erst bekannt, nachdem
    /// „Aufwachen + Abstand“ schon vorbei ist, kommt die Erinnerung eine Minute nach dem Bekanntwerden.
    func fireTimes(_ setting: ReminderSetting, on day: Date) -> [Date] {
        guard setting.usesWakeAnchor, let anchor = setting.wakeAnchor else {
            return setting.times.compactMap { $0.date(on: day, calendar: calendar) }
        }
        guard let latest = anchor.latest.date(on: day, calendar: calendar) else { return [] }
        guard let wake = context.wake, calendar.isDate(wake.wokeAt, inSameDayAs: day), wake.wokeAt < latest else {
            return [latest]
        }
        let planned = wake.wokeAt.addingTimeInterval(Double(anchor.offsetMinutes) * 60)
        let earliest = wake.noticedAt.addingTimeInterval(WakeEvent.lateDelay)
        return [min(max(planned, earliest), latest)]
    }

    /// GtG-Sätze des Tages: aus der Datenbank, wenn bekannt, sonst aus dem Log.
    private func gtgSetTimes(on day: Date) -> [Date] {
        if let sets = context.gtgSets, calendar.isDate(sets.day, inSameDayAs: day) {
            return sets.times
        }
        return log.entries(.gtg, on: day, calendar: calendar)
    }

    /// Kürzerer Gym-Tag am Tag nach `day`.
    private func gymShortDay(after day: Date) -> GymShortDay? {
        guard let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) else { return nil }
        return context.gymShortDays.first { calendar.isDate($0.day, inSameDayAs: next) }
    }

    /// Ein Satz streicht den nächsten Termin nach ihm; ist das Tagesziel erreicht, sind alle erledigt.
    private func gtgSlots(_ setting: ReminderSetting, on day: Date) -> [Slot] {
        guard setting.isScheduled(on: day, calendar: calendar) else { return [] }
        let sets = gtgSetTimes(on: day)
        let isComplete = sets.count >= context.gtgDailyTarget
        let times = setting.times.compactMap { $0.date(on: day, calendar: calendar) }
        return times.enumerated().map { index, time in
            // Fenster seit dem vorigen Termin (beim ersten seit Mitternacht).
            let start = index == 0 ? day : times[index - 1]
            let hasSet = sets.contains { (index == 0 ? $0 >= start : $0 > start) && $0 <= time }
            return Slot(time: time, isDone: isComplete || hasSet)
        }
    }

    /// Am fälligen Tag. Ist er erreicht oder vorbei, heute bzw. morgen, wenn die Uhrzeit heute schon vorbei ist,
    /// bis ein neuer Test den Termin verschiebt.
    private func maxTestSlot(_ setting: ReminderSetting, on day: Date, now: Date) -> Slot? {
        guard let due = context.maxTestDue else { return nil }
        let today = calendar.startOfDay(for: now)
        var target = max(calendar.startOfDay(for: due), today)
        if target == today, let todaysTime = fireTimes(setting, on: today).first, todaysTime <= now {
            target = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        }
        guard calendar.isDate(day, inSameDayAs: target), let fire = fireTimes(setting, on: day).first else { return nil }
        return Slot(time: fire, isDone: false)
    }

    // MARK: - Texte (Variante 3B: mit Serie und Stand; 3C: Abhaken in der Mitteilung)

    /// Titel und Text der Mitteilung an diesem Tag.
    public func text(for kind: ReminderKind, on day: Date, now: Date) -> (title: String, body: String) {
        let isToday = calendar.isDate(day, inSameDayAs: now)
        let streak = log.streak(kind, before: day, calendar: calendar)
        switch kind {
        case .handstand:
            let title = streak >= 2 ? String(localized: "Handstand · Serie \(streak) Tage") : kind.title
            return (title, String(localized: "Heute fehlt noch. Ein paar Sekunden an der Wand reichen."))
        case .gtg:
            let done = isToday ? gtgSetTimes(on: day).count : 0
            return (kind.title, String(localized: "Zeit für einen Satz. Heute \(done) von \(context.gtgDailyTarget)."))
        case .creatine:
            return (kind.title, String(localized: "Schon genommen? Hak es direkt hier ab."))
        case .phoneAway:
            return (kind.title, String(localized: "Zeit, das Handy wegzulegen. Gute Nacht!"))
        case .maxTest:
            return (
                String(localized: "Zeit für einen Max-Test"),
                String(localized: "Wie viele Klimmzüge schaffst du heute? Teste deine Bestwerte und sieh deinen Fortschritt.")
            )
        case .saturdaySession:
            let title = streak >= 2 ? String(localized: "Samstagseinheit · \(streak) in Folge") : kind.title
            return (title, String(localized: "Deine Einheit für zu Hause steht an."))
        case .protein:
            guard let protein = context.protein else { return (kind.title, "") }
            return (
                String(localized: "Protein: \(Int(protein.grams)) von \(Int(protein.goal)) g"),
                String(localized: "Dir fehlen noch \(Int(max(protein.goal - protein.grams, 0))) g für heute.")
            )
        case .gymHours:
            return gymHoursText(on: day)
        }
    }

    /// Am Vorabend (Variante 2B): „Morgen schließt das Gym um 14:00“ · „Push ist geplant. Fang am besten bis 12:30 an.“
    private func gymHoursText(on day: Date) -> (title: String, body: String) {
        guard let short = gymShortDay(after: day) else { return (ReminderKind.gymHours.title, "") }
        let planned = short.workoutName.map { String(localized: "\($0) ist geplant.") } ?? String(localized: "Morgen ist ein Gym-Tag.")
        guard let closing = short.closingText, let start = short.latestStartText else {
            return (String(localized: "Morgen ist das Gym geschlossen"), planned)
        }
        return (
            String(localized: "Morgen schließt das Gym um \(closing)"),
            String(localized: "\(planned) Fang am besten bis \(start) an.")
        )
    }

    /// Stand für die Tagesleiste, z. B. „3 von 5 Sätzen“.
    private func detail(for kind: ReminderKind, on day: Date) -> String? {
        switch kind {
        case .gtg:
            let done = gtgSetTimes(on: day).count
            return String(localized: "\(done) von \(context.gtgDailyTarget) Sätzen")
        case .protein:
            return context.protein.map { String(localized: "\(Int($0.grams)) von \(Int($0.goal)) g") }
        case .handstand, .saturdaySession:
            let streak = log.streak(kind, before: day, calendar: calendar) + (log.isLogged(kind, on: day, calendar: calendar) ? 1 : 0)
            return streak >= 2 ? String(localized: "Serie \(streak) Tage") : nil
        case .gymHours:
            return gymShortDay(after: day).map { short in
                short.closingText.map { String(localized: "Morgen nur bis \($0)") } ?? String(localized: "Morgen geschlossen")
            }
        case .creatine, .phoneAway, .maxTest:
            return log.entries(kind, on: day, calendar: calendar).last.map { $0.formatted(date: .omitted, time: .shortened) }
        }
    }
}

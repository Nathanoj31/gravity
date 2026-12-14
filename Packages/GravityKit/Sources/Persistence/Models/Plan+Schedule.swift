import Foundation

// MARK: - Feste Wochentage (Schema V6)

/// Ein Trainingstag mit festem Termin, z. B. „Push am Montag, 14.12.“.
public struct ScheduledPlanDay {
    public let day: PlanDay
    /// Tagesbeginn des Termins.
    public let date: Date

    public init(day: PlanDay, date: Date) {
        self.day = day
        self.date = date
    }

    /// UserDefaults-Schlüssel: zuletzt beantwortete Karte „verpasst“ (`key`), damit sie nicht wiederkommt.
    public static let handledMissedKey = "plans.missedDayHandled"

    /// Kennung für „schon beantwortet“ (Karte „verpasst“): Tag und Datum.
    public var key: String {
        "\(day.id.uuidString)|\(Int(date.timeIntervalSince1970))"
    }
}

public extension PlanDay {
    /// Feste Wochentage wie `Calendar` (1 = Sonntag … 7 = Samstag). Leer = der Tag rotiert nur der Reihe nach.
    var weekdays: Set<Int> {
        get {
            let values = (weekdaysRaw ?? "").split(separator: ",").compactMap { Int($0) }
            return Set(values.filter { (1...7).contains($0) })
        }
        set {
            weekdaysRaw = newValue.isEmpty ? nil : newValue.sorted().map(String.init).joined(separator: ",")
        }
    }
}

public extension Plan {
    /// Mindestens ein Tag hat einen festen Wochentag: Dann bestimmt der Kalender, was dran ist, nicht die Reihenfolge.
    var hasFixedWeekdays: Bool {
        orderedDays.contains { !$0.weekdays.isEmpty }
    }

    /// Tage, die an diesem Datum geplant sind (meist einer), in Plan-Reihenfolge.
    func scheduledDays(on date: Date, calendar: Calendar = .current) -> [PlanDay] {
        let weekday = calendar.component(.weekday, from: date)
        return orderedDays.filter { $0.weekdays.contains(weekday) }
    }

    /// Heute geplanter Tag, solange heute noch kein Training aus diesem Plan beendet wurde, sonst der nächste Termin
    /// in den folgenden sieben Tagen. `nil` ohne feste Wochentage.
    func nextScheduledDay(now: Date, calendar: Calendar = .current) -> ScheduledPlanDay? {
        guard hasFixedWeekdays else { return nil }
        let today = calendar.startOfDay(for: now)
        let trainedToday = lastFinishedWorkout.map { calendar.isDate($0.workout.startedAt, inSameDayAs: now) } ?? false
        for offset in (trainedToday ? 1 : 0)...7 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            if let day = scheduledDays(on: date, calendar: calendar).first {
                return ScheduledPlanDay(day: day, date: date)
            }
        }
        return nil
    }

    /// Fester Termin von gestern oder vorgestern, an dem nicht trainiert wurde und seitdem auch nicht (Variante 3C).
    /// Maßgeblich ist der jüngste Termin: Wurde danach aus diesem Plan trainiert, ist nichts mehr offen.
    func missedScheduledDay(now: Date, calendar: Calendar = .current) -> ScheduledPlanDay? {
        guard hasFixedWeekdays else { return nil }
        let today = calendar.startOfDay(for: now)
        for offset in 1...2 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today),
                  let day = scheduledDays(on: date, calendar: calendar).first else { continue }
            // Plan erst danach angelegt oder seit dem Termin trainiert: nichts verpasst.
            if createdAt >= calendar.date(byAdding: .day, value: 1, to: date) ?? date { return nil }
            if let last = lastFinishedWorkout, last.workout.startedAt >= date { return nil }
            return ScheduledPlanDay(day: day, date: date)
        }
        return nil
    }
}

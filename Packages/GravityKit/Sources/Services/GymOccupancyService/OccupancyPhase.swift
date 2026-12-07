import Foundation

/// Wie ein Stundenwert einzuordnen ist (SY-05). Die Website liefert für jeden Wochentag einen
/// typischen Verlauf. Nur für heute lässt sich sagen, was schon vorbei ist und was noch kommt.
public enum OccupancyPhase: Hashable, Sendable {
    /// Heute, schon vorbei.
    case past
    /// Heute, die laufende Stunde.
    case current
    /// Heute, noch nicht erreicht: ein erwarteter Wert.
    case upcoming
    /// Ein anderer Wochentag: typischer Verlauf.
    case typical
}

/// Ob das Gym laut den Daten gerade offen ist und wann wieder Werte kommen.
public enum OccupancyTodayStatus: Hashable, Sendable {
    /// Die Website meldet eine laufende Stunde.
    case open(OccupancySlot)
    /// Heute kommen noch Stunden, die erste ab `hour`.
    case opensLater(hour: Int)
    /// Heute nichts mehr. `nextDay` und `hour` nennen die nächsten Werte, falls es welche gibt.
    case closedForToday(nextDay: GymWeekday?, hour: Int?)
}

public extension GymWeekday {
    /// Der folgende Wochentag, nach Sonntag wieder Montag.
    var next: GymWeekday {
        let all = Self.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
}

public extension GymWeekOccupancy {
    /// Einordnung einer Stunde von `day` zum Zeitpunkt `now`.
    func phase(of slot: OccupancySlot, on day: GymWeekday, now: Date = .now, calendar: Calendar = .current) -> OccupancyPhase {
        guard day == GymWeekday(date: now, calendar: calendar) else { return .typical }
        if slot.isCurrent { return .current }
        return slot.hour <= calendar.component(.hour, from: now) ? .past : .upcoming
    }

    /// Zustand für heute: offen, öffnet später oder für heute vorbei.
    func todayStatus(now: Date = .now, calendar: Calendar = .current) -> OccupancyTodayStatus {
        if let current { return .open(current) }
        let today = GymWeekday(date: now, calendar: calendar)
        let hour = calendar.component(.hour, from: now)
        if let first = slots(on: today).first(where: { $0.hour > hour }) {
            return .opensLater(hour: first.hour)
        }
        var day = today.next
        while day != today {
            if let first = slots(on: day).first { return .closedForToday(nextDay: day, hour: first.hour) }
            day = day.next
        }
        return .closedForToday(nextDay: nil, hour: nil)
    }
}

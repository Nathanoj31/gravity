import Foundation

/// Wochentage im Gravity-Stil. Zählung wie `Calendar` (1 = Sonntag … 7 = Samstag), Anzeige ab Montag.
public extension GravityFormat {
    /// Reihenfolge Montag bis Sonntag als `Calendar`-Wochentage.
    static let mondayFirstWeekdays = [2, 3, 4, 5, 6, 7, 1]

    /// „Montag“.
    static func weekdayName(_ weekday: Int) -> String {
        germanCalendar.weekdaySymbols[(weekday - 1 + 7) % 7]
    }

    /// „Mo“.
    static func weekdayShort(_ weekday: Int) -> String {
        String(germanCalendar.shortWeekdaySymbols[(weekday - 1 + 7) % 7].prefix(2))
    }

    /// „Montag“, „Morgen“ oder „Heute“ für einen Termin in den nächsten Tagen.
    static func relativeWeekday(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "Heute") }
        if isDay(date, after: now, calendar: calendar) {
            return String(localized: "Morgen")
        }
        return weekdayName(calendar.component(.weekday, from: date))
    }

    private static func isDay(_ date: Date, after now: Date, calendar: Calendar) -> Bool {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) else { return false }
        return calendar.isDate(date, inSameDayAs: tomorrow)
    }

    private static var germanCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar
    }
}

public extension GravityFormat {
    /// Kopfzeile für den nächsten Plan-Tag bei festen Wochentagen (Variante 2A, 14.12.2026):
    /// „Heute dran · Montag“, nach dem Training „Als Nächstes · Morgen“, an freien Tagen „Ruhetag · Freitag dran“.
    static func upNextLead(scheduledFor date: Date, isDoneToday: Bool, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return String(localized: "Heute dran · \(weekdayName(calendar.component(.weekday, from: date)))")
        }
        let when = relativeWeekday(date, now: now, calendar: calendar)
        if isDoneToday { return String(localized: "Als Nächstes · \(when)") }
        return String(localized: "Ruhetag · \(when) dran")
    }
}

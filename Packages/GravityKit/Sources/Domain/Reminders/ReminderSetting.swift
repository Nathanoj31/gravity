import Foundation

/// Uhrzeit einer Erinnerung, unabhängig vom Datum.
public struct ReminderTime: Codable, Hashable, Comparable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(_ hour: Int, _ minute: Int = 0) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    public var minutesOfDay: Int { hour * 60 + minute }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.minutesOfDay < rhs.minutesOfDay
    }

    /// Zeitpunkt an diesem Tag.
    public func date(on day: Date, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }

    /// „9:00“, „22:45“.
    public var text: String {
        String(format: "%d:%02d", hour, minute)
    }
}

/// „X Minuten nach dem Aufwachen, spätestens um …“ (Variante 6A, 17.12.2026).
///
/// Das Aufwachen kommt aus den Schlafdaten der Apple Watch in Apple Health. Kommt bis zur spätesten
/// Uhrzeit kein Aufwachen an (Uhr nicht getragen, iPhone gesperrt), gilt die späteste Uhrzeit.
public struct WakeAnchor: Codable, Hashable, Sendable {
    /// Minuten nach dem Aufwachen, 0…240.
    public var offsetMinutes: Int
    /// Ersatz-Uhrzeit und Obergrenze.
    public var latest: ReminderTime

    public init(offsetMinutes: Int = 30, latest: ReminderTime = ReminderTime(10)) {
        self.offsetMinutes = min(max(offsetMinutes, 0), Self.maximumOffset)
        self.latest = latest
    }

    public static let maximumOffset = 240
    public static let step = 5
}

/// Einstellung einer Erinnerung: an/aus, Uhrzeiten und Wochentage.
public struct ReminderSetting: Codable, Hashable, Sendable, Identifiable {
    public let kind: ReminderKind
    public var isEnabled: Bool
    /// Aufsteigend sortiert, nie leer.
    public private(set) var times: [ReminderTime]
    /// Wochentage wie `Calendar.component(.weekday:)`: 1 = Sonntag … 7 = Samstag.
    public var weekdays: Set<Int>
    /// Gesetzt: kommt X Minuten nach dem Aufwachen statt zur festen Uhrzeit. Nur bei
    /// `ReminderKind.supportsWakeAnchor`; ältere gespeicherte Einstellungen haben keinen Wert.
    public var wakeAnchor: WakeAnchor?

    public var id: ReminderKind { kind }

    /// Ob die Erinnerung gerade am Aufwachen hängt.
    public var usesWakeAnchor: Bool {
        kind.supportsWakeAnchor && wakeAnchor != nil
    }

    public init(kind: ReminderKind, isEnabled: Bool = true, times: [ReminderTime], weekdays: Set<Int> = ReminderSetting.everyDay) {
        self.kind = kind
        self.isEnabled = isEnabled
        self.times = []
        self.weekdays = weekdays
        setTimes(times)
    }

    public static let everyDay: Set<Int> = Set(1...7)

    /// Setzt die Uhrzeiten: sortiert, ohne Doppelte; bei Erinnerungen mit nur einer Uhrzeit nur die erste.
    public mutating func setTimes(_ newTimes: [ReminderTime]) {
        var unique = Array(Set(newTimes)).sorted()
        if !kind.allowsMultipleTimes { unique = Array(unique.prefix(1)) }
        if !unique.isEmpty { times = unique }
    }

    public func isScheduled(on day: Date, calendar: Calendar) -> Bool {
        !kind.usesWeekdays || weekdays.contains(calendar.component(.weekday, from: day))
    }

    /// Standards nach Jonathans Wunsch (10.12.2026).
    public static func standard(for kind: ReminderKind) -> ReminderSetting {
        switch kind {
        case .handstand: ReminderSetting(kind: kind, times: [ReminderTime(22, 45)])
        case .gtg:
            // Mittwoch, Freitag, Sonntag
            ReminderSetting(kind: kind, times: [10, 13, 16, 19].map { ReminderTime($0) }, weekdays: [4, 6, 1])
        case .creatine: ReminderSetting(kind: kind, times: [ReminderTime(9)])
        case .phoneAway: ReminderSetting(kind: kind, times: [ReminderTime(23, 30)])
        case .maxTest: ReminderSetting(kind: kind, times: [ReminderTime(10)])
        case .saturdaySession: ReminderSetting(kind: kind, times: [ReminderTime(10)], weekdays: [7])
        case .protein: ReminderSetting(kind: kind, times: [ReminderTime(20)])
        case .gymHours: ReminderSetting(kind: kind, times: [ReminderTime(20)])
        }
    }
}

/// Alle Erinnerungs-Einstellungen. Fehlt eine (z. B. neu hinzugekommene Art), gilt ihr Standard.
public struct ReminderSettings: Codable, Hashable, Sendable {
    private var stored: [ReminderSetting]

    public init(_ settings: [ReminderSetting] = []) {
        stored = settings
    }

    public subscript(kind: ReminderKind) -> ReminderSetting {
        get { stored.first { $0.kind == kind } ?? .standard(for: kind) }
        set {
            stored.removeAll { $0.kind == kind }
            stored.append(newValue)
        }
    }

    /// In fester Reihenfolge (`ReminderKind.allCases`).
    public var all: [ReminderSetting] {
        ReminderKind.allCases.map { self[$0] }
    }
}

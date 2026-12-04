import Foundation

/// Auswertungszeitraum der Detailansichten: 7 Tage, 30 Tage, 3 Monate, 1 Jahr oder alles.
///
/// Zeiträume sind rollierend und enden mit dem heutigen Tag, z. B. „5. Nov. – 4. Dez.“.
/// Über einen Versatz lassen sie sich Schritt für Schritt in die Vergangenheit schieben.
public enum TimeRange: String, CaseIterable, Identifiable, Sendable {
    case week
    case month
    case quarter
    case year
    case all

    public var id: Self { self }

    /// Kurzform für den Umschalter, z. B. `7 T`.
    public var shortTitle: String {
        switch self {
        case .week: String(localized: "7 T")
        case .month: String(localized: "30 T")
        case .quarter: String(localized: "3 M")
        case .year: String(localized: "1 J")
        case .all: String(localized: "Alles")
        }
    }

    /// Bezeichnung für Vergleiche, z. B. „ggü. vorherigen 30 Tagen“.
    public var previousTitle: String {
        switch self {
        case .week: String(localized: "ggü. vorherigen 7 Tagen")
        case .month: String(localized: "ggü. vorherigen 30 Tagen")
        case .quarter: String(localized: "ggü. vorherigen 3 Monaten")
        case .year: String(localized: "ggü. Vorjahr")
        case .all: ""
        }
    }

    /// Lässt sich der Zeitraum verschieben und mit einem vorherigen vergleichen?
    public var isShiftable: Bool { self != .all }

    /// Sinnvolle Gruppierung für Balken und Punkte im Diagramm.
    public var bucket: Calendar.Component {
        switch self {
        case .week, .month: .day
        case .quarter: .weekOfYear
        case .year, .all: .month
        }
    }

    /// Länge eines Zeitraums als Kalenderschritt.
    private var length: (component: Calendar.Component, value: Int)? {
        switch self {
        case .week: (.day, 7)
        case .month: (.day, 30)
        case .quarter: (.month, 3)
        case .year: (.year, 1)
        case .all: nil
        }
    }

    /// Zeitraum, der `offset` Schritte vor dem aktuellen liegt (0 = endet heute, -1 = davor …).
    /// `.all` reicht immer von `Date.distantPast` bis Ende heute.
    public func interval(offset: Int = 0, now: Date = .now, calendar: Calendar = .current) -> DateInterval {
        let startOfToday = calendar.startOfDay(for: now)
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        guard let length else { return DateInterval(start: .distantPast, end: endOfToday) }
        let end = calendar.date(byAdding: length.component, value: length.value * offset, to: endOfToday) ?? endOfToday
        let start = calendar.date(byAdding: length.component, value: -length.value, to: end) ?? end
        return DateInterval(start: start, end: end)
    }
}

/// Gewählter Zeitraum samt Versatz, z. B. „30 Tage, einen Schritt zurück“.
public struct TimeRangeSelection: Hashable, Sendable {
    public var range: TimeRange {
        didSet { if range != oldValue { offset = 0 } }
    }

    /// 0 = aktueller Zeitraum, negative Werte liegen in der Vergangenheit.
    public private(set) var offset: Int

    public init(range: TimeRange = .month, offset: Int = 0) {
        self.range = range
        self.offset = range.isShiftable ? min(offset, 0) : 0
    }

    public var canStepForward: Bool { offset < 0 }
    public var canStepBack: Bool { range.isShiftable }

    public mutating func stepBack() {
        if canStepBack { offset -= 1 }
    }

    public mutating func stepForward() {
        if canStepForward { offset += 1 }
    }

    public func interval(now: Date = .now, calendar: Calendar = .current) -> DateInterval {
        range.interval(offset: offset, now: now, calendar: calendar)
    }

    /// Der Zeitraum direkt davor, zum Vergleichen. `nil` bei „Alles“.
    public func previousInterval(now: Date = .now, calendar: Calendar = .current) -> DateInterval? {
        range.isShiftable ? range.interval(offset: offset - 1, now: now, calendar: calendar) : nil
    }
}

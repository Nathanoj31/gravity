import Foundation

/// Zeitraum, den der Trainingskalender im Verlauf zeigt (AN-05).
public enum CalendarScope: String, CaseIterable, Hashable, Sendable {
    case week
    case month
    case year

    var component: Calendar.Component {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
}

/// Ein Trainingstag im Kalender: alle Gym-Trainings eines Tages zusammengefasst.
public struct TrainingDay: Hashable, Sendable {
    public var sessions: Int
    public var duration: TimeInterval
    public var volume: Double

    public init(sessions: Int = 0, duration: TimeInterval = 0, volume: Double = 0) {
        self.sessions = sessions
        self.duration = duration
        self.volume = volume
    }

    /// Stufe 0–4 für die Färbung wie bei der GitHub-Heatmap.
    ///
    /// Maßstab ist die Trainingszeit des Tages: Sie gibt es auch bei importierten Trainings ohne Sätze.
    /// Ein Tag mit Training hat immer mindestens Stufe 1, auch wenn die Dauer fehlt.
    public var level: Int {
        guard sessions > 0 else { return 0 }
        let minutes = duration / 60
        switch minutes {
        case ..<30: return 1
        case ..<60: return 2
        case ..<90: return 3
        default: return 4
        }
    }

    public static let maxLevel = 4
}

/// Spalte der Jahres-Heatmap, in der ein Monat beginnt (für die Monatsbeschriftung).
public struct MonthStart: Hashable, Sendable {
    public var column: Int
    public var month: Date
}

/// Datumslogik des Trainingskalenders: Zeiträume, Monatsraster und Jahres-Heatmap.
///
/// Reine Rechenlogik ohne SwiftUI, damit die Raster testbar bleiben. Die Woche beginnt am Montag (`Calendar.gravity`).
public struct TrainingCalendar: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .gravity) {
        self.calendar = calendar
    }

    // MARK: - Trainingstage

    /// Trainingstage aus den Kennzahlen, Schlüssel ist der Tagesbeginn.
    public func days(from digests: [WorkoutDigest]) -> [Date: TrainingDay] {
        digests.reduce(into: [:]) { result, digest in
            let day = calendar.startOfDay(for: digest.startedAt)
            var entry = result[day, default: TrainingDay()]
            entry.sessions += 1
            entry.duration += digest.duration
            entry.volume += digest.volume
            result[day] = entry
        }
    }

    // MARK: - Zeiträume

    /// Woche, Monat oder Jahr, in dem `date` liegt.
    public func interval(of scope: CalendarScope, containing date: Date) -> DateInterval {
        calendar.dateInterval(of: scope.component, for: date) ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
    }

    /// Derselbe Zeitraum `offset` Schritte früher (negativ) oder später (positiv).
    public func shift(_ date: Date, scope: CalendarScope, by offset: Int) -> Date {
        calendar.date(byAdding: scope.component, value: offset, to: date) ?? date
    }

    /// Der Zeitraum davor, z. B. für den Vergleich mit dem Vorzeitraum.
    public func previousInterval(of scope: CalendarScope, containing date: Date) -> DateInterval {
        interval(of: scope, containing: shift(interval(of: scope, containing: date).start, scope: scope, by: -1))
    }

    /// Jeder Tag eines Zeitraums als Tagesbeginn.
    public func days(in interval: DateInterval) -> [Date] {
        var result: [Date] = []
        var day = calendar.startOfDay(for: interval.start)
        while day < interval.end {
            result.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    // MARK: - Raster

    /// Monat als Wochenzeilen, Montag zuerst. Tage außerhalb des Monats sind `nil`.
    public func monthWeeks(containing date: Date) -> [[Date?]] {
        weeks(of: days(in: interval(of: .month, containing: date)))
    }

    /// Jahr als Wochenspalten wie die GitHub-Heatmap: jede Spalte Montag bis Sonntag.
    /// Tage außerhalb des Jahres sind `nil`.
    public func yearColumns(containing date: Date) -> [[Date?]] {
        weeks(of: days(in: interval(of: .year, containing: date)))
    }

    /// Spalten der Jahres-Heatmap, in denen ein neuer Monat beginnt, mit dem Monatsbeginn.
    public func monthStarts(in columns: [[Date?]]) -> [MonthStart] {
        columns.enumerated().compactMap { index, column in
            guard let first = column.compactMap({ $0 }).first(where: { calendar.component(.day, from: $0) == 1 }) else { return nil }
            return MonthStart(column: index, month: first)
        }
    }

    /// Teilt aufeinanderfolgende Tage in Wochen zu je 7 Feldern; vorne und hinten mit `nil` aufgefüllt.
    private func weeks(of days: [Date]) -> [[Date?]] {
        guard let first = days.first else { return [] }
        let leading = [Date?](repeating: nil, count: weekdayIndex(of: first))
        let cells = leading + days.map(Optional.some)
        let padded = cells + [Date?](repeating: nil, count: (7 - cells.count % 7) % 7)
        return stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<$0 + 7]) }
    }

    /// Position eines Tages in der Woche: 0 = Montag … 6 = Sonntag (bei `Calendar.gravity`).
    public func weekdayIndex(of date: Date) -> Int {
        (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
    }
}

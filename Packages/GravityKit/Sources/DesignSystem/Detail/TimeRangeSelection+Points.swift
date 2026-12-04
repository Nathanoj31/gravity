import Foundation

public extension TimeRangeSelection {
    /// Teilt Punkte in den gewählten und den vorherigen Zeitraum. Die Punkte des vorherigen sind
    /// um eine Zeitraumlänge nach vorn verschoben, damit sie im Diagramm als Vergleichslinie darüber liegen.
    func split(
        _ points: [DetailChartPoint],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> (current: [DetailChartPoint], previous: [DetailChartPoint]) {
        let shown = self.interval(now: now, calendar: calendar)
        let current = points.filter { shown.contains($0.date) && $0.date < shown.end }
        guard let before = self.previousInterval(now: now, calendar: calendar) else { return (current, []) }
        let shift = shown.start.timeIntervalSince(before.start)
        let previous = points
            .filter { before.contains($0.date) && $0.date < before.end }
            .map { DetailChartPoint(date: $0.date.addingTimeInterval(shift), value: $0.value) }
        return (current, previous)
    }
}

public extension DetailChartPoint {
    /// Summiert Werte je Kalender-Abschnitt (Tag, Woche, Monat). Jeder Punkt liegt am Beginn seines Abschnitts.
    static func summed(_ points: [DetailChartPoint], by component: Calendar.Component, calendar: Calendar = .current) -> [DetailChartPoint] {
        var sums: [Date: Double] = [:]
        for point in points {
            let start = calendar.dateInterval(of: component, for: point.date)?.start ?? calendar.startOfDay(for: point.date)
            sums[start, default: 0] += point.value
        }
        return sums.map { DetailChartPoint(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
    }
}

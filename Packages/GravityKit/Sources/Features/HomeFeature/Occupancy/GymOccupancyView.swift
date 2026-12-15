import Charts
import DesignSystem
import GymOccupancyService
import SwiftUI

/// Auslastung je Wochentag und Stunde: jetzt, Tagesverlauf, beste Zeiten und Wochenüberblick (SY-05).
struct GymOccupancyView: View {
    let model: GymOccupancyModel
    @State private var day = GymWeekday(date: .now)

    var body: some View {
        DetailScreen("Gym-Auslastung") {
            hero
        } content: {
            if let week = model.week {
                details(week)
            }
        }
        .refreshable { await model.load(forceRefresh: true) }
        .task { await model.load() }
    }

    // MARK: Kopfbereich

    @ViewBuilder
    private var hero: some View {
        switch model.state {
        case .idle, .loading:
            // Skeleton statt Drehrad: Wert, Tagesleiste und Diagramm sind gleich an ihrem Platz.
            VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                SkeletonBlock(width: 90, height: 12)
                SkeletonBlock(width: 150, height: 38, radius: 8)
                SkeletonBlock(height: 34, radius: 17)
                SkeletonBlock(height: 170, radius: 12)
            }
            .skeletonShimmer()
        case .unavailable(let message):
            PanelEmptyState(
                "Nicht verfügbar",
                message: message,
                systemImage: "wifi.exclamationmark",
                tint: GravityColor.Data.occupancy,
                isFramed: false
            )
        case .loaded(let week):
            header(week)
            WeekdayBar(selection: $day)
            let slots = week.slots(on: day)
            if slots.isEmpty {
                PanelEmptyState(
                    "Keine Daten",
                    message: "Für diesen Tag liefert die Website keine Werte.",
                    systemImage: "calendar.badge.exclamationmark",
                    tint: GravityColor.Data.occupancy,
                    isFramed: false
                )
            } else {
                let phases = slots.map { week.phase(of: $0, on: day) }
                OccupancyDayChart(slots: slots, phases: phases, scaleMaximum: week.weekPeak)
                    .frame(height: 220)
                legend(phases: phases, average: OccupancyDaySummary(slots: slots).average)
                Text(dataNote(week, slots: slots))
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Kopf: offen die Auslastung jetzt, sonst ein klar benannter Tagesschnitt.
    /// Geschlossen färbt die Einordnung neutral, weil sie kein aktueller Zustand ist.
    @ViewBuilder
    private func header(_ week: GymWeekOccupancy) -> some View {
        let isToday = day == GymWeekday(date: .now)
        let average = OccupancyDaySummary(slots: week.slots(on: day)).average
        if isToday, case .open(let current) = week.todayStatus() {
            DetailHeader(
                value: "\(current.percentage)",
                unit: "%",
                caption: "Jetzt · Stand \(week.fetchedAt.formatted(date: .omitted, time: .shortened))",
                rating: current.levelText,
                ratingColor: OccupancyStyle.color(for: current.percentage)
            )
        } else {
            DetailHeader(
                value: average.map(String.init) ?? "–",
                unit: "%",
                caption: isToday ? closedCaption(week) : String(localized: "Ø \(day.longName) · typischer Tag"),
                rating: average.map { Self.levelText($0) },
                ratingColor: GravityColor.textSecondary
            )
        }
    }

    /// „Geschlossen · erwarteter Ø ab 9 Uhr“ oder „Geschlossen · Ø heute“.
    private func closedCaption(_ week: GymWeekOccupancy) -> String {
        switch week.todayStatus() {
        case .opensLater(let hour): String(localized: "Geschlossen · erwarteter Ø ab \(hour) Uhr")
        default: String(localized: "Geschlossen · Ø heute")
        }
    }

    /// Legende nur mit dem, was im Diagramm zu sehen ist.
    private func legend(phases: [OccupancyPhase], average: Int?) -> some View {
        HStack(spacing: GravitySpacing.medium) {
            if phases.contains(.typical) {
                legendItem("Typischer Verlauf", color: OccupancyStyle.expected)
            } else {
                if phases.contains(.past) { legendItem("Vorbei", color: OccupancyStyle.past) }
                if phases.contains(.current) { legendItem("Jetzt", color: OccupancyStyle.current) }
                if phases.contains(.upcoming) { legendItem("Erwartet", color: OccupancyStyle.expected) }
            }
            Spacer(minLength: 0)
            if let average {
                legendItem("Ø \(average) %", color: GravityColor.textSecondary, isLine: true)
            }
        }
        .font(.gravity(.caption))
        .foregroundStyle(GravityColor.textSecondary)
    }

    private func legendItem(_ title: String, color: Color, isLine: Bool = false) -> some View {
        HStack(spacing: 4) {
            if isLine {
                Capsule().fill(color).frame(width: 12, height: 2)
            } else {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            }
            Text(title)
        }
    }

    /// Metadaten unter dem Diagramm: welche Stunden die Website liefert und wie aktuell sie sind.
    private func dataNote(_ week: GymWeekOccupancy, slots: [OccupancySlot]) -> String {
        let stand = week.fetchedAt.formatted(date: .omitted, time: .shortened)
        guard let first = slots.first, let last = slots.last else { return String(localized: "Stand \(stand)") }
        return String(localized: "Werte laut Website für \(first.hour)–\(last.hour + 1) Uhr · Stand \(stand)")
    }

    // MARK: Inhalt

    @ViewBuilder
    private func details(_ week: GymWeekOccupancy) -> some View {
        let slots = week.slots(on: day)
        let summary = OccupancyDaySummary(slots: slots)
        let isToday = day == GymWeekday(date: .now)

        if isToday, let current = week.current {
            RangeScale(
                bands: OccupancyStyle.bands,
                value: Double(current.percentage),
                headline: String(localized: "Gerade ist es"),
                detail: comparisonText(current: current, summary: summary)
            )
        }

        if !slots.isEmpty {
            StatGrid(statItems(summary: summary, slots: slots), accent: GravityColor.Data.occupancy)

            if !summary.quietest.isEmpty {
                GravityPanel(
                    isToday ? "Beste Zeiten heute" : "Beste Zeiten am \(day.longName)",
                    footer: isToday ? "Nur Stunden, die noch kommen." : nil
                ) {
                    ForEach(summary.quietest) { slot in
                        PanelRow(
                            slot.timeSpan,
                            value: "\(slot.percentage) %",
                            systemImage: "leaf.fill",
                            color: OccupancyStyle.color(for: slot.percentage),
                            detail: slot.levelText
                        )
                    }
                }
            }
        }

        if let hours = model.openingHours {
            OpeningHoursPanel(hours: hours)
        }

        GravityPanel("Woche im Überblick", footer: "Quelle: Website des Gyms · Herunterziehen zum Aktualisieren") {
            ForEach(GymWeekday.allCases) { weekday in
                WeekOverviewRow(
                    weekday: weekday,
                    slots: week.slots(on: weekday),
                    scaleMaximum: week.weekPeak,
                    isSelected: weekday == day
                ) {
                    withAnimation(.snappy) { day = weekday }
                }
            }
        }
    }

    private func statItems(summary: OccupancyDaySummary, slots: [OccupancySlot]) -> [StatItem] {
        var items: [StatItem] = []
        if let peak = summary.peak {
            items.append(StatItem("Spitze", value: "\(peak.percentage) %", detail: peak.timeSpan))
        }
        if let average = summary.average {
            items.append(StatItem("Tagesschnitt", value: "\(average) %", detail: Self.levelText(average)))
        }
        if let quiet = summary.quietest.first {
            items.append(StatItem("Am ruhigsten", value: "\(quiet.hour):00", detail: "\(quiet.percentage) %"))
        }
        let calmHours = slots.filter { $0.percentage < 25 }.count
        items.append(StatItem("Ruhige Stunden", value: "\(calmHours) von \(slots.count)", detail: "unter 25 % · wenig los"))
        return items
    }

    /// Vergleicht die aktuelle Stunde mit dem Tagesschnitt, z. B. „12 Prozentpunkte über dem Schnitt“.
    private func comparisonText(current: OccupancySlot, summary: OccupancyDaySummary) -> String? {
        guard let average = summary.average else { return nil }
        let difference = current.percentage - average
        if abs(difference) < 3 { return String(localized: "Etwa so voll wie im Tagesschnitt (\(average) %).") }
        let direction = difference > 0 ? String(localized: "über") : String(localized: "unter")
        return String(localized: "\(abs(difference)) Prozentpunkte \(direction) dem Tagesschnitt (\(average) %).")
    }

    static func levelText(_ percentage: Int) -> String {
        OccupancySlot(hour: 0, percentage: percentage).levelText
    }
}

/// Tagesverlauf als Balken je Stunde, gleicher Maßstab für alle Tage der Woche.
/// Jeder Balken steht auf der Null-Linie; die Farbe sagt nur, ob die Stunde vorbei, jetzt oder erwartet ist.
private struct OccupancyDayChart: View {
    let slots: [OccupancySlot]
    let phases: [OccupancyPhase]
    let scaleMaximum: Int

    private struct Bar: Identifiable {
        let slot: OccupancySlot
        let phase: OccupancyPhase
        var id: Int { slot.hour }
        let floor: Double = 0
        var start: Double { Double(slot.hour) - 0.38 }
        var end: Double { Double(slot.hour) + 0.38 }
        var value: Double { Double(slot.percentage) }
        var color: Color { OccupancyStyle.fill(for: phase) }
    }

    private var bars: [Bar] {
        zip(slots, phases).map { Bar(slot: $0, phase: $1) }
    }

    /// Balken als `RectangleMark` mit Start und Ende auf beiden Achsen. `BarMark(xStart:xEnd:y:)` legt bei
    /// Zahlen-Achsen nur einen schmalen Streifen auf Höhe des Werts ab (die „schwebenden Pillen“), und
    /// `BarMark` kennt keine Variante mit festen Grenzen auf beiden Achsen.
    private func barMark(_ bar: Bar) -> some ChartContent {
        let xStart: PlottableValue<Double> = .value("Beginn", bar.start)
        let xEnd: PlottableValue<Double> = .value("Ende", bar.end)
        let yStart: PlottableValue<Double> = .value("Boden", bar.floor)
        let yEnd: PlottableValue<Double> = .value("Auslastung", bar.value)
        return RectangleMark(xStart: xStart, xEnd: xEnd, yStart: yStart, yEnd: yEnd)
            .foregroundStyle(bar.color)
            .cornerRadius(4)
    }

    var body: some View {
        let average = OccupancyDaySummary(slots: slots).average
        Chart {
            ForEach(bars) { bar in
                barMark(bar)
            }
            if let average {
                RuleMark(y: .value("Durchschnitt", Double(average)))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 4]))
            }
        }
        .chartYScale(domain: 0...max(Double(scaleMaximum) * 1.1, 30))
        .chartXScale(domain: Double((slots.first?.hour ?? 0)) - 0.6...Double((slots.last?.hour ?? 23)) + 0.6)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel {
                    if let percent = value.as(Double.self) {
                        Text("\(Int(percent.rounded())) %")
                    }
                }
                .foregroundStyle(GravityColor.textTertiary)
            }
        }
        .chartXAxis {
            AxisMarks(values: slots.map(\.hour).filter { $0 % 3 == 0 }.map { Double($0) }) { value in
                AxisValueLabel {
                    if let hour = value.as(Double.self) {
                        Text("\(Int(hour)) Uhr")
                    }
                }
                .foregroundStyle(GravityColor.textTertiary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tagesverlauf der Auslastung")
        .accessibilityValue(slots.map { "\($0.hour) Uhr \($0.percentage) Prozent" }.joined(separator: ", "))
    }
}

/// Wochentage als Pillen-Leiste, passend zum Zeitraum-Umschalter.
private struct WeekdayBar: View {
    @Binding var selection: GymWeekday

    var body: some View {
        HStack(spacing: 2) {
            ForEach(GymWeekday.allCases) { weekday in
                let isSelected = weekday == selection
                let isToday = weekday == GymWeekday(date: .now)
                Button {
                    withAnimation(.snappy) { selection = weekday }
                } label: {
                    Text(weekday.shortName)
                        .font(.gravity(.subheadline, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? GravityColor.textPrimary : (isToday ? GravityColor.Data.occupancy : GravityColor.textSecondary))
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if isSelected { Capsule().fill(GravityColor.surfaceElevated) }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(GravityColor.surface.opacity(0.8), in: .capsule)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Eine Zeile im Wochenüberblick: Tag, Mini-Verlauf und Tagesschnitt.
private struct WeekOverviewRow: View {
    let weekday: GymWeekday
    let slots: [OccupancySlot]
    let scaleMaximum: Int
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        let average = OccupancyDaySummary(slots: slots).average
        Button(action: onSelect) {
            HStack(spacing: GravitySpacing.small) {
                Text(weekday.shortName)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(isSelected ? GravityColor.Data.occupancy : GravityColor.textPrimary)
                    .frame(width: 28, alignment: .leading)
                HStack(alignment: .bottom, spacing: 1.5) {
                    ForEach(slots) { slot in
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(OccupancyStyle.color(for: slot.percentage).opacity(isSelected ? 1 : 0.7))
                            .frame(height: max(2, 26 * CGFloat(slot.percentage) / CGFloat(max(scaleMaximum, 1))))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 26, alignment: .bottom)
                Text(average.map { "Ø \($0) %" } ?? "–")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(width: 60, alignment: .trailing)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(weekday.longName)
        .accessibilityValue(average.map { "Durchschnitt \($0) Prozent" } ?? "Keine Daten")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension GymWeekday {
    var longName: String {
        switch self {
        case .mon: String(localized: "Montag")
        case .tue: String(localized: "Dienstag")
        case .wed: String(localized: "Mittwoch")
        case .thu: String(localized: "Donnerstag")
        case .fri: String(localized: "Freitag")
        case .sat: String(localized: "Samstag")
        case .sun: String(localized: "Sonntag")
        }
    }
}

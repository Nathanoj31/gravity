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
            ProgressView().frame(maxWidth: .infinity, minHeight: 240)
        case .unavailable(let message):
            PanelEmptyState(
                "Nicht verfügbar",
                message: message,
                systemImage: "wifi.exclamationmark",
                tint: GravityColor.occupancy,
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
                    tint: GravityColor.occupancy,
                    isFramed: false
                )
            } else {
                OccupancyDayChart(slots: slots, scaleMaximum: week.weekPeak)
                    .frame(height: 220)
                legend
            }
        }
    }

    @ViewBuilder
    private func header(_ week: GymWeekOccupancy) -> some View {
        let isToday = day == GymWeekday(date: .now)
        if isToday, let current = week.current {
            DetailHeader(
                value: "\(current.percentage)",
                unit: "%",
                caption: "Jetzt · Stand \(week.fetchedAt.formatted(date: .omitted, time: .shortened))",
                rating: current.levelText,
                ratingColor: OccupancyStyle.color(for: current.percentage)
            )
        } else {
            let average = OccupancyDaySummary(slots: week.slots(on: day)).average
            DetailHeader(
                value: average.map(String.init) ?? "–",
                unit: "%",
                caption: isToday ? "Gerade geschlossen · Ø des Tages" : "Ø \(day.longName)",
                rating: average.map { Self.levelText($0) },
                ratingColor: OccupancyStyle.color(for: average ?? 0)
            )
        }
    }

    private var legend: some View {
        HStack(spacing: GravitySpacing.medium) {
            legendItem("Vergangen", color: OccupancyStyle.past)
            legendItem("Jetzt", color: GravityColor.accent)
            legendItem("Erwartet", color: OccupancyStyle.future)
            Spacer(minLength: 0)
            legendItem("Ø Tag", color: GravityColor.textSecondary, isLine: true)
        }
        .font(.caption)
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
            StatGrid(statItems(summary: summary, slots: slots), accent: GravityColor.occupancy)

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
        if let first = slots.first, let last = slots.last {
            items.append(StatItem("Daten für", value: "\(first.hour)–\(last.hour + 1) Uhr", detail: "\(slots.count) Stunden"))
        }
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
private struct OccupancyDayChart: View {
    let slots: [OccupancySlot]
    let scaleMaximum: Int

    var body: some View {
        let average = OccupancyDaySummary(slots: slots).average
        Chart {
            ForEach(slots) { slot in
                // Feste Balkenbreite über Start und Ende: `.ratio` ist auf einer Zahlen-Achse nicht definiert
                // und ergab ungültige Rahmen (Balken unsichtbar).
                BarMark(
                    xStart: .value("Beginn", Double(slot.hour) - 0.36),
                    xEnd: .value("Ende", Double(slot.hour) + 0.36),
                    y: .value("Auslastung", Double(slot.percentage))
                )
                .foregroundStyle(fill(for: slot))
                .cornerRadius(4)
            }
            if let average {
                RuleMark(y: .value("Durchschnitt", Double(average)))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                    .annotation(position: .top, alignment: .leading, spacing: 4) {
                        Text("Ø \(average) %")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.background)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(GravityColor.textSecondary, in: .capsule)
                    }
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
                        Text("\(Int(hour))")
                    }
                }
                .foregroundStyle(GravityColor.textTertiary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tagesverlauf der Auslastung")
        .accessibilityValue(slots.map { "\($0.hour) Uhr \($0.percentage) Prozent" }.joined(separator: ", "))
    }

    private func fill(for slot: OccupancySlot) -> AnyShapeStyle {
        if slot.isCurrent {
            AnyShapeStyle(GravityColor.accent)
        } else if slot.isFuture {
            AnyShapeStyle(OccupancyStyle.future)
        } else {
            AnyShapeStyle(LinearGradient(colors: [GravityColor.occupancy, OccupancyStyle.past], startPoint: .top, endPoint: .bottom))
        }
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
                        .font(.subheadline.weight(isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? GravityColor.textPrimary : (isToday ? GravityColor.occupancy : GravityColor.textSecondary))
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
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? GravityColor.occupancy : GravityColor.textPrimary)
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
                    .font(.subheadline.weight(.semibold))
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

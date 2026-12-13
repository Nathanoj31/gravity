import DesignSystem
import Foundation
import InsightsEngine
import SwiftUI

/// Farbe einer Heatmap-Stufe als Sternkarte (Runde 5, Wahl 10B vom 13.12.2026): Tage ohne Training sind
/// schwache Sterne, Trainingstage leuchten in der Kraft-Farbe, je mehr, desto heller.
/// Trainingstage sind Daten, keine Aktion – deshalb nicht die Akzentfarbe (docs/design-system.md, „Farben“).
enum HeatmapColor {
    static func color(level: Int) -> Color {
        let opacities = [0, 0.5, 0.68, 0.85, 1]
        guard level > 0 else { return .white.opacity(0.22) }
        return GravityColor.Data.strength.opacity(opacities[min(level, TrainingDay.maxLevel)])
    }

    /// Leuchten um einen Trainingstag; ohne Training kein Leuchten.
    static func glow(level: Int) -> Color {
        level > 0 ? GravityColor.Data.strength.opacity(0.35 + 0.15 * Double(min(level, TrainingDay.maxLevel))) : .clear
    }
}

/// Bedienungshilfe-Text eines Tages.
private func accessibilityText(for day: Date, trainingDay: TrainingDay?) -> String {
    let date = GravityFormat.day(day)
    guard let trainingDay, trainingDay.sessions > 0 else { return "\(date), kein Training" }
    let sessions = trainingDay.sessions == 1 ? "1 Training" : "\(trainingDay.sessions) Trainings"
    return "\(date), \(sessions), \(GravityFormat.duration(trainingDay.duration))"
}

private let weekdaySymbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

// MARK: - Woche

/// Schlanke Säulen auf einer Grundlinie (Variante A, 11.12.): keine Spur mehr, Höhe nach Trainingszeit,
/// Minuten über der Säule und eine gestrichelte Ø-Linie der Trainingstage dieser Woche.
///
/// Nur zuhause trainiert: kurze violette Säule ohne Minuten. Leere Tage: kleiner grauer Stummel.
struct WeekStrip: View {
    let days: [Date]
    let trainingDays: [Date: TrainingDay]
    var homeDays: Set<Date> = []
    let calendar: TrainingCalendar
    let now: Date
    @Binding var selection: Date?

    /// Ab dieser Trainingszeit ist die Säule voll.
    private let fullDuration: TimeInterval = 90 * 60
    private let barHeight: CGFloat = 96
    private let barWidth: CGFloat = 14
    private let stubHeight: CGFloat = 4
    private let labelHeight: CGFloat = 16

    var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            ZStack(alignment: .bottom) {
                averageLine
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        bar(for: day)
                    }
                }
                Rectangle()
                    .fill(GravityColor.textPrimary.opacity(0.1))
                    .frame(height: 1)
            }
            .frame(height: barHeight + labelHeight + GravitySpacing.xxSmall)

            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dateLabel(for: day)
                }
            }
        }
    }

    // MARK: Säule

    private func bar(for day: Date) -> some View {
        let trainingDay = gymDay(day)
        let isHomeOnly = trainingDay == nil && homeDays.contains(day)
        let isSelected = selection == day
        let isFuture = day > now
        return Button {
            selection = isSelected ? nil : day
        } label: {
            VStack(spacing: GravitySpacing.xxSmall) {
                if let trainingDay {
                    Text(Self.minuteValue(trainingDay.duration))
                        .font(.gravity(.caption2, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? GravityColor.textPrimary : GravityColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(height: labelHeight)
                }
                Capsule(style: .continuous)
                    .fill(fill(trainingDay: trainingDay, isHomeOnly: isHomeOnly, isFuture: isFuture))
                    .frame(width: barWidth, height: height(trainingDay: trainingDay, isHomeOnly: isHomeOnly))
                    .padding(3)
                    .overlay {
                        if isSelected {
                            Capsule(style: .continuous).stroke(GravityColor.textPrimary, lineWidth: 1.5)
                        }
                    }
                    .padding(.bottom, -3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(for: day, trainingDay: trainingDay))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func height(trainingDay: TrainingDay?, isHomeOnly: Bool) -> CGFloat {
        if let trainingDay { return barHeight(for: trainingDay.duration) }
        return isHomeOnly ? barWidth : stubHeight
    }

    private func fill(trainingDay: TrainingDay?, isHomeOnly: Bool, isFuture: Bool) -> Color {
        if trainingDay != nil { return GravityColor.Data.strength }
        if isHomeOnly { return GravityColor.Data.home }
        return GravityColor.textPrimary.opacity(isFuture ? 0.06 : 0.12)
    }

    private func barHeight(for duration: TimeInterval) -> CGFloat {
        max(barHeight * min(duration / fullDuration, 1), barWidth)
    }

    // MARK: Ø-Linie

    /// Ø-Trainingszeit der Gym-Tage dieser Woche; ohne Training keine Linie.
    private var average: TimeInterval? {
        let durations = days.compactMap { gymDay($0)?.duration }.filter { $0 > 0 }
        guard !durations.isEmpty else { return nil }
        return durations.reduce(0, +) / Double(durations.count)
    }

    @ViewBuilder
    private var averageLine: some View {
        if let average {
            let offset = barHeight(for: average)
            ZStack(alignment: .bottomTrailing) {
                DashedBaseline()
                    .stroke(GravityColor.textPrimary.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .frame(height: 1)
                Text("Ø \(Self.minuteValue(average))")
                    .font(.gravity(.caption2, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.bottom, GravitySpacing.xxSmall)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, offset)
            .accessibilityHidden(true)
        }
    }

    // MARK: Datum

    private func dateLabel(for day: Date) -> some View {
        let isToday = calendar.calendar.isDate(day, inSameDayAs: now)
        let isFuture = day > now
        return VStack(spacing: 1) {
            Text(weekdaySymbols[calendar.weekdayIndex(of: day)])
                .font(.gravity(.caption2, weight: .medium))
                .foregroundStyle(GravityColor.textTertiary)
            Text("\(calendar.calendar.component(.day, from: day))")
                .font(.gravity(.footnote, weight: isToday ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(isFuture ? GravityColor.textTertiary : GravityColor.textPrimary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                // Heute: helle Kapsel statt roter Zahl.
                .background(isToday ? GravityColor.textPrimary.opacity(0.16) : .clear, in: .capsule)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func gymDay(_ day: Date) -> TrainingDay? {
        trainingDays[day].flatMap { $0.sessions > 0 ? $0 : nil }
    }

    /// Nur die Zahl für die Säule, z. B. „45“ oder „1:20“.
    static func minuteValue(_ duration: TimeInterval) -> String {
        let total = max(Int((duration / 60).rounded()), 1)
        return total < 60 ? "\(total)" : String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Waagrechte Linie über die ganze Breite (für gestrichelte Ø-Linien).
private struct DashedBaseline: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Monat

/// Monatsraster mit Montag zuerst; Trainingstage als Kreise in der Kraft-Farbe nach Stufe.
struct MonthGrid: View {
    let weeks: [[Date?]]
    let trainingDays: [Date: TrainingDay]
    var homeDays: Set<Date> = []
    let calendar: TrainingCalendar
    let now: Date
    @Binding var selection: Date?

    private let spacing: CGFloat = 6

    var body: some View {
        VStack(spacing: spacing) {
            HStack(spacing: spacing) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.gravity(.caption2, weight: .medium))
                        .foregroundStyle(GravityColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: spacing) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            cell(for: day)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, minHeight: 38)
                        }
                    }
                }
            }
        }
    }

    private func cell(for day: Date) -> some View {
        let trainingDay = trainingDays[day]
        let level = trainingDay?.level ?? 0
        let isSelected = selection == day
        let isToday = calendar.calendar.isDate(day, inSameDayAs: now)
        let isFuture = day > now
        return Button {
            selection = isSelected ? nil : day
        } label: {
            // Kreise statt Kacheln: nur Trainingstage sind gefüllt, heute hat einen weißen Ring.
            Text("\(calendar.calendar.component(.day, from: day))")
                .font(.gravity(.footnote, weight: level > 0 ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(level > 0 ? GravityColor.textPrimary : (isFuture ? GravityColor.textTertiary : GravityColor.textSecondary))
                .frame(width: 34, height: 34)
                .background(level > 0 ? HeatmapColor.color(level: level) : .clear, in: .circle)
                .shadow(color: HeatmapColor.glow(level: level), radius: 7)
                .overlay {
                    // Nur zuhause trainiert: violetter Ring statt Füllung (Variante 5C).
                    if level == 0, homeDays.contains(day) {
                        Circle().strokeBorder(GravityColor.Data.home, lineWidth: 2.5)
                    }
                }
                .overlay {
                    if isSelected || isToday {
                        Circle().stroke(GravityColor.textPrimary, lineWidth: isSelected ? 2.5 : 1.5)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 38)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(for: day, trainingDay: trainingDay))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Jahr

/// Jahresübersicht als zwölf kleine Monate (3 × 4), jeder Tag ein Punkt in der Kraft-Farbe nach Stufe.
/// Antippen eines Tages wählt ihn aus wie im Monatsraster.
struct YearHeatmap: View {
    let year: Int
    let trainingDays: [Date: TrainingDay]
    var homeDays: Set<Date> = []
    let calendar: TrainingCalendar
    let now: Date
    @Binding var selection: Date?

    private let dotSpacing: CGFloat = 2

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GravitySpacing.small), count: 3), spacing: GravitySpacing.medium) {
                ForEach(1...12, id: \.self) { month in
                    miniMonth(month)
                }
            }
            legend
        }
    }

    private func miniMonth(_ month: Int) -> some View {
        let start = calendar.calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? now
        let weeks = calendar.monthWeeks(containing: start)
        return VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(start.formatted(.dateTime.month(.abbreviated).locale(GravityFormat.locale)))
                .font(.gravity(.caption2, weight: .semibold))
                .foregroundStyle(GravityColor.textSecondary)
            VStack(spacing: dotSpacing) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    HStack(spacing: dotSpacing) {
                        ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                            dot(for: day)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func dot(for day: Date?) -> some View {
        if let day {
            let trainingDay = trainingDays[day]
            let isSelected = selection == day
            let isFuture = day > now
            Button {
                selection = isSelected ? nil : day
            } label: {
                let level = isFuture ? 0 : trainingDay?.level ?? 0
                // Sternkarte: Trainingstage groß und leuchtend, andere Tage nur kleine schwache Sterne.
                Circle()
                    .fill(isFuture ? Color.white.opacity(0.1) : HeatmapColor.color(level: level))
                    .scaleEffect(level > 0 ? 1 : 0.45)
                    .shadow(color: HeatmapColor.glow(level: level), radius: 3)
                    .overlay {
                        if (trainingDay?.level ?? 0) == 0, homeDays.contains(day) {
                            Circle().strokeBorder(GravityColor.Data.home, lineWidth: 1.5)
                        }
                    }
                    .overlay {
                        if isSelected {
                            Circle().stroke(GravityColor.textPrimary, lineWidth: 1.5)
                        }
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityText(for: day, trainingDay: trainingDay))
        } else {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
        }
    }

    private var legend: some View {
        HStack(spacing: 3) {
            Spacer()
            Text("Weniger")
                .padding(.trailing, GravitySpacing.xxSmall)
            ForEach(0...TrainingDay.maxLevel, id: \.self) { level in
                Circle()
                    .fill(HeatmapColor.color(level: level))
                    .frame(width: level > 0 ? 10 : 5, height: level > 0 ? 10 : 5)
                    .shadow(color: HeatmapColor.glow(level: level), radius: 3)
                    .frame(width: 10, height: 10)
            }
            Text("Mehr")
                .padding(.leading, GravitySpacing.xxSmall)
        }
        .font(.gravity(.caption2))
        .foregroundStyle(GravityColor.textTertiary)
        .accessibilityHidden(true)
    }
}

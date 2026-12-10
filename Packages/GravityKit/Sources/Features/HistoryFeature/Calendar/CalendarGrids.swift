import DesignSystem
import Foundation
import InsightsEngine
import SwiftUI

/// Farbe einer Heatmap-Stufe: leer dunkelgrau, dann immer kräftiger in der Kraft-Farbe.
/// Trainingstage sind Daten, keine Aktion – deshalb nicht die Akzentfarbe (docs/design-system.md, „Farben“).
enum HeatmapColor {
    static func color(level: Int) -> Color {
        let opacities = [0, 0.35, 0.55, 0.78, 1]
        guard level > 0 else { return GravityColor.surfaceElevated }
        return GravityColor.Data.strength.opacity(opacities[min(level, TrainingDay.maxLevel)])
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

/// Sieben schmale Säulen: Höhe nach Trainingszeit, darüber die Minuten. Leere Tage sind eine flache Spur.
///
/// Spur und Füllung haben denselben festen Eckenradius, damit der Balken sauber in der Spur sitzt.
struct WeekStrip: View {
    let days: [Date]
    let trainingDays: [Date: TrainingDay]
    var homeDays: Set<Date> = []
    let calendar: TrainingCalendar
    let now: Date
    @Binding var selection: Date?

    /// Ab dieser Trainingszeit ist die Säule voll.
    private let fullDuration: TimeInterval = 120 * 60
    private let barHeight: CGFloat = 64
    private let cornerRadius: CGFloat = 7

    var body: some View {
        HStack(alignment: .bottom, spacing: GravitySpacing.xSmall) {
            ForEach(days, id: \.self) { day in
                column(for: day)
            }
        }
    }

    private func column(for day: Date) -> some View {
        let trainingDay = trainingDays[day].flatMap { $0.sessions > 0 ? $0 : nil }
        let isSelected = selection == day
        let isToday = calendar.calendar.isDate(day, inSameDayAs: now)
        let isFuture = day > now
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return Button {
            selection = isSelected ? nil : day
        } label: {
            VStack(spacing: GravitySpacing.xxSmall) {
                Text(trainingDay.map { Self.minutes($0.duration) } ?? " ")
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                ZStack(alignment: .bottom) {
                    shape.fill(GravityColor.surfaceElevated.opacity(isFuture ? 0.4 : 1))
                    if let trainingDay {
                        shape
                            .fill(HeatmapColor.color(level: trainingDay.level))
                            .frame(height: max(barHeight * min(trainingDay.duration / fullDuration, 1), cornerRadius * 2))
                    }
                }
                .frame(height: barHeight)
                .overlay { outline(shape, isHomeOnly: trainingDay == nil && homeDays.contains(day), isSelected: isSelected) }

                VStack(spacing: 1) {
                    Text(weekdaySymbols[calendar.weekdayIndex(of: day)])
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(GravityColor.textTertiary)
                    Text("\(calendar.calendar.component(.day, from: day))")
                        .font(.footnote.weight(isToday ? .bold : .medium))
                        .monospacedDigit()
                        .foregroundStyle(isFuture ? GravityColor.textTertiary : GravityColor.textPrimary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        // Heute: helle Kapsel statt roter Zahl.
                        .background(isToday ? GravityColor.textPrimary.opacity(0.16) : .clear, in: .capsule)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(for: day, trainingDay: trainingDay))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Nur zuhause trainiert: violetter Rand statt Füllung (Variante 5C); ausgewählt: weißer Rand.
    @ViewBuilder
    private func outline(_ shape: RoundedRectangle, isHomeOnly: Bool, isSelected: Bool) -> some View {
        if isSelected {
            shape.stroke(GravityColor.textPrimary, lineWidth: 2)
        } else if isHomeOnly {
            shape.strokeBorder(GravityColor.Data.home, lineWidth: 2)
        }
    }

    /// Kurz für die Beschriftung über der Säule, z. B. „45 min“ oder „1:20 h“.
    static func minutes(_ duration: TimeInterval) -> String {
        let total = max(Int((duration / 60).rounded()), 1)
        return total < 60 ? "\(total) min" : String(format: "%d:%02d h", total / 60, total % 60)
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
                        .font(.caption2.weight(.medium))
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
                .font(.footnote.weight(level > 0 ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(level > 0 ? GravityColor.textPrimary : (isFuture ? GravityColor.textTertiary : GravityColor.textSecondary))
                .frame(width: 34, height: 34)
                .background(level > 0 ? HeatmapColor.color(level: level) : .clear, in: .circle)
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
                .font(.caption2.weight(.semibold))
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
                Circle()
                    .fill(isFuture ? GravityColor.surfaceElevated.opacity(0.4) : HeatmapColor.color(level: trainingDay?.level ?? 0))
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
                    .frame(width: 10, height: 10)
            }
            Text("Mehr")
                .padding(.leading, GravitySpacing.xxSmall)
        }
        .font(.caption2)
        .foregroundStyle(GravityColor.textTertiary)
        .accessibilityHidden(true)
    }
}

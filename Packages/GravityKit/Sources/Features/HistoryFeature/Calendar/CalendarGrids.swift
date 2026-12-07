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
                .overlay {
                    if isSelected {
                        shape.stroke(GravityColor.textPrimary, lineWidth: 2)
                    }
                }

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

    /// Kurz für die Beschriftung über der Säule, z. B. „45 min“ oder „1:20 h“.
    static func minutes(_ duration: TimeInterval) -> String {
        let total = max(Int((duration / 60).rounded()), 1)
        return total < 60 ? "\(total) min" : String(format: "%d:%02d h", total / 60, total % 60)
    }
}

// MARK: - Monat

/// Monatsraster mit Montag zuerst; Trainingstage in der Kraft-Farbe nach Stufe.
struct MonthGrid: View {
    let weeks: [[Date?]]
    let trainingDays: [Date: TrainingDay]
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
            Text("\(calendar.calendar.component(.day, from: day))")
                .font(.footnote.weight(level > 0 ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(level > 0 ? GravityColor.textPrimary : (isFuture ? GravityColor.textTertiary : GravityColor.textSecondary))
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(
                    isFuture && level == 0 ? GravityColor.surfaceElevated.opacity(0.4) : HeatmapColor.color(level: level),
                    in: .rect(cornerRadius: 10, style: .continuous)
                )
                .overlay {
                    if isSelected || isToday {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isSelected ? GravityColor.textPrimary : GravityColor.textSecondary, lineWidth: isSelected ? 2 : 1)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(for: day, trainingDay: trainingDay))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Jahr

/// Jahres-Heatmap wie bei GitHub: eine Spalte je Woche, Montag oben. Scrollt seitlich und startet bei der aktuellen Woche.
struct YearHeatmap: View {
    let columns: [[Date?]]
    let trainingDays: [Date: TrainingDay]
    let calendar: TrainingCalendar
    let now: Date
    @Binding var selection: Date?

    private let cell: CGFloat = 13
    private let gap: CGFloat = 3
    private let labelHeight: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
                weekdayLabels
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        VStack(alignment: .leading, spacing: gap) {
                            monthLabels
                            HStack(alignment: .top, spacing: gap) {
                                ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                                    VStack(spacing: gap) {
                                        ForEach(Array(column.enumerated()), id: \.offset) { _, day in
                                            square(for: day)
                                        }
                                    }
                                    .id(index)
                                }
                            }
                        }
                        .padding(.trailing, GravitySpacing.xxSmall)
                    }
                    .scrollIndicators(.hidden)
                    .onAppear { scrollToFocus(proxy) }
                    .onChange(of: columns.first?.compactMap { $0 }.first) { scrollToFocus(proxy) }
                }
            }
            legend
        }
    }

    /// Mo, Mi, Fr links neben den Zeilen wie bei GitHub.
    private var weekdayLabels: some View {
        VStack(alignment: .leading, spacing: gap) {
            // Feste Breite: Ein Color.clear ohne Breite würde die halbe Karte belegen und die Heatmap zur Seite drücken.
            Color.clear.frame(width: 0, height: labelHeight)
            ForEach(0..<7, id: \.self) { row in
                Text(row.isMultiple(of: 2) && row < 6 ? weekdaySymbols[row] : "")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(GravityColor.textTertiary)
                    .frame(height: cell)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityHidden(true)
    }

    private var monthLabels: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.frame(width: CGFloat(columns.count) * (cell + gap), height: labelHeight)
            ForEach(calendar.monthStarts(in: columns), id: \.column) { start in
                Text(start.month.formatted(.dateTime.month(.abbreviated).locale(GravityFormat.locale)))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(GravityColor.textTertiary)
                    .fixedSize()
                    .offset(x: CGFloat(start.column) * (cell + gap))
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func square(for day: Date?) -> some View {
        if let day {
            let trainingDay = trainingDays[day]
            let isSelected = selection == day
            let isFuture = day > now
            Button {
                selection = isSelected ? nil : day
            } label: {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(isFuture ? GravityColor.surfaceElevated.opacity(0.4) : HeatmapColor.color(level: trainingDay?.level ?? 0))
                    .frame(width: cell, height: cell)
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(GravityColor.textPrimary, lineWidth: 1.5)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityText(for: day, trainingDay: trainingDay))
        } else {
            Color.clear.frame(width: cell, height: cell)
        }
    }

    private var legend: some View {
        HStack(spacing: gap) {
            Spacer()
            Text("Weniger")
                .padding(.trailing, GravitySpacing.xxSmall)
            ForEach(0...TrainingDay.maxLevel, id: \.self) { level in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(HeatmapColor.color(level: level))
                    .frame(width: cell, height: cell)
            }
            Text("Mehr")
                .padding(.leading, GravitySpacing.xxSmall)
        }
        .font(.caption2)
        .foregroundStyle(GravityColor.textTertiary)
        .accessibilityHidden(true)
    }

    /// Im laufenden Jahr zur aktuellen Woche, sonst zum Jahresende scrollen.
    private func scrollToFocus(_ proxy: ScrollViewProxy) {
        let focus = columns.firstIndex { column in
            column.contains { $0.map { calendar.calendar.isDate($0, equalTo: now, toGranularity: .weekOfYear) } ?? false }
        } ?? columns.count - 1
        proxy.scrollTo(max(focus, 0), anchor: .trailing)
    }
}

import Analytics
import Charts
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Schlaf aus Apple Health neben der Trainingsleistung: Dauer mit Trainingstagen, Schlaffenster je Nacht mit
/// Volumen, Vergleich nach gutem und kurzem Schlaf und drei Verläufe auf einer Zeitachse.
struct SleepDetailView: View {
    let nights: [SleepNight]

    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var range = TimeRangeSelection(range: .month)

    private let calendar = Calendar.current

    var body: some View {
        SkeletonGate(.detail, title: "Schlaf") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let interval = range.interval()
        let shown = nights.filter { interval.contains($0.end) }
        let digests = WorkoutAnalytics.cached(workouts).digests.filter { $0.isGymSession && interval.contains($0.startedAt) }
        let regularity = SleepRegularity(shown, calendar: calendar)
        DetailScreen("Schlaf") {
            DetailHeader(
                value: shown.isEmpty ? "–" : GravityFormat.hours(average(shown.map(\.asleep))),
                caption: String(localized: "Ø pro Nacht · \(GravityFormat.dateRange(interval))"),
                rating: regularity.map { SleepText.rating($0.rating) },
                ratingColor: regularity.map { SleepText.color($0.rating) } ?? GravityColor.textSecondary
            )
            durationChart(shown, digests: digests, interval: interval)
                .frame(height: 200)
            TimeRangeBar(selection: $range, ranges: [.week, .month, .quarter])
        } content: {
            if shown.isEmpty {
                PanelEmptyState(
                    "Kein Schlaf in diesem Zeitraum",
                    message: "Gravity liest Schlaf aus Apple Health, z. B. von der Apple Watch oder dem Schlafplan auf dem iPhone.",
                    systemImage: "bed.double.fill"
                )
            } else {
                stats(shown, regularity: regularity)
                windowsPanel(digests: WorkoutAnalytics.cached(workouts).digests)
                comparisonPanel(SleepPerformance(nights: shown, digests: digests, calendar: calendar))
                timelinePanel(shown, digests: digests, interval: interval)
            }
        }
    }

    // MARK: - Dauer mit Trainingstagen

    /// Schlafdauer je Nacht als Balken, darunter ein Punkt an jedem Trainingstag.
    private func durationChart(_ shown: [SleepNight], digests: [WorkoutDigest], interval: DateInterval) -> some View {
        let trainingDays = Set(digests.map { calendar.startOfDay(for: $0.startedAt) })
        let top = max(10, (shown.map(\.asleep).max() ?? 0) / 3_600 + 1)
        return Chart {
            ForEach(shown, id: \.end) { night in
                BarMark(
                    x: .value("Nacht", calendar.startOfDay(for: night.end), unit: .day),
                    y: .value("Stunden", night.asleep / 3_600)
                )
                .foregroundStyle(GravityColor.Data.sleep.opacity(night == shown.last ? 1 : 0.6))
                .cornerRadius(3)
            }
            RuleMark(y: .value("7 Stunden", SleepPerformance.restedThreshold / 3_600))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .foregroundStyle(GravityColor.textTertiary)
            ForEach(Array(trainingDays), id: \.self) { day in
                PointMark(x: .value("Training", day, unit: .day), y: .value("Stunden", -0.8))
                    .foregroundStyle(GravityColor.Data.strength)
                    .symbolSize(28)
            }
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartYScale(domain: -1.5...top)
        .chartYAxis {
            AxisMarks(values: [0, 4, 8]) { value in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel { Text("\(value.as(Int.self) ?? 0) h") }
            }
        }
        .accessibilityLabel(Text("Schlafdauer je Nacht, Trainingstage als Punkte"))
    }

    // MARK: - Kennzahlen

    private func stats(_ shown: [SleepNight], regularity: SleepRegularity?) -> some View {
        var items = [
            StatItem(String(localized: "Ø Dauer"), value: GravityFormat.hours(average(shown.map(\.asleep)))),
            StatItem(
                String(localized: "Nächte ab 7 h"),
                value: "\(shown.filter { $0.asleep >= SleepPerformance.restedThreshold }.count) / \(shown.count)"
            ),
        ]
        if let regularity {
            items += [
                StatItem(
                    String(localized: "Einschlafen"),
                    value: GravityFormat.deviation(regularity.bedtimeDeviation),
                    detail: String(localized: "Ø \(SleepText.clock(sinceNoon: regularity.averageBedtime)) Uhr")
                ),
                StatItem(
                    String(localized: "Aufwachen"),
                    value: GravityFormat.deviation(regularity.wakeDeviation),
                    detail: String(localized: "Ø \(SleepText.clock(sinceNoon: regularity.averageWake)) Uhr")
                ),
            ]
        }
        return StatGrid(items, accent: GravityColor.Data.sleep)
    }

    // MARK: - Schlaffenster

    /// Die letzten 14 Nächte als Streifen von Einschlafen bis Aufwachen, rechts das Volumen des Tages danach.
    private func windowsPanel(digests: [WorkoutDigest]) -> some View {
        let recent = Array(nights.suffix(SleepRegularity.defaultNights))
        let domain = SleepWindowDomain(recent, calendar: calendar)
        let volumeByDay = Dictionary(grouping: digests.filter(\.isGymSession)) { calendar.startOfDay(for: $0.startedAt) }
            .mapValues { $0.reduce(0) { $0 + $1.volume } }
        return GravityPanel(
            "Schlaffenster",
            footer: "Letzte 14 Nächte. Rechts das Trainingsvolumen am Tag danach."
        ) {
            VStack(spacing: 6) {
                ForEach(recent, id: \.end) { night in
                    HStack(spacing: GravitySpacing.xSmall) {
                        Text(night.end.formatted(.dateTime.day().month(.twoDigits).locale(GravityFormat.locale)))
                            .frame(width: 44, alignment: .leading)
                            .foregroundStyle(GravityColor.textTertiary)
                        GeometryReader { proxy in
                            let span = domain.range(of: night, width: proxy.size.width, calendar: calendar)
                            Capsule()
                                .fill(GravityColor.Data.sleep.opacity(night == recent.last ? 1 : 0.6))
                                .frame(width: max(span.upperBound - span.lowerBound, 2), height: 9)
                                .offset(x: span.lowerBound, y: 3)
                        }
                        .frame(height: 15)
                        Text(volumeByDay[calendar.startOfDay(for: night.end)].map(volumeText) ?? "–")
                            .fontWeight(.semibold)
                            .foregroundStyle(
                                volumeByDay[calendar.startOfDay(for: night.end)] == nil
                                    ? GravityColor.textTertiary
                                    : GravityColor.Data.strength
                            )
                            .frame(width: 48, alignment: .trailing)
                    }
                    .font(.gravity(.caption).monospacedDigit())
                }
                hourAxis(domain)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Schlaffenster der letzten 14 Nächte mit Trainingsvolumen"))
        }
    }

    /// Volle Stunden unter den Schlaffenstern, bündig mit den Streifen.
    private func hourAxis(_ domain: SleepWindowDomain) -> some View {
        HStack(spacing: GravitySpacing.xSmall) {
            Color.clear.frame(width: 44, height: 1)
            GeometryReader { proxy in
                ForEach(domain.hours(), id: \.self) { hour in
                    Text(SleepText.clock(sinceNoon: hour).prefix(2))
                        .fixedSize()
                        .position(x: domain.position(hour, width: proxy.size.width), y: 6)
                }
            }
            .frame(height: 12)
            Color.clear.frame(width: 48, height: 1)
        }
        .font(.gravity(.caption2))
        .foregroundStyle(GravityColor.textTertiary)
    }

    // MARK: - Gut gegen kurz geschlafen

    private func comparisonPanel(_ performance: SleepPerformance) -> some View {
        GravityPanel(
            "Training nach gutem und kurzem Schlaf",
            footer: "Gym-Trainings im Zeitraum, je nachdem ob du die Nacht davor mindestens 7 Stunden geschlafen hast."
        ) {
            if performance.hasEnoughData {
                comparisonRow(
                    String(localized: "Volumen je Training"),
                    rested: performance.rested.averageVolume,
                    short: performance.short.averageVolume,
                    format: volumeText
                )
                comparisonRow(
                    String(localized: "Arbeitssätze je Training"),
                    rested: performance.rested.averageSets,
                    short: performance.short.averageSets
                ) { GravityFormat.number($0, maxFractionDigits: 1) }
                comparisonRow(
                    String(localized: "Dauer je Training"),
                    rested: performance.rested.averageDuration,
                    short: performance.short.averageDuration,
                    format: GravityFormat.duration
                )
                Text(
                    "\(GravityFormat.count(performance.rested.trainings, "Training", "Trainings")) nach ≥ 7 h, "
                        + "\(GravityFormat.count(performance.short.trainings, "Training", "Trainings")) nach < 7 h"
                )
                .font(.gravity(.caption))
                .foregroundStyle(GravityColor.textTertiary)
            } else {
                Text(
                    "Noch zu wenig Trainings für einen Vergleich: Es braucht je mindestens 2 nach gutem und nach kurzem Schlaf. "
                        + "Ein längerer Zeitraum hilft."
                )
                .font(SleepDetailFont.note)
                .foregroundStyle(GravityColor.textSecondary)
            }
        }
    }

    private func comparisonRow(
        _ title: String,
        rested: Double,
        short: Double,
        format: @escaping (Double) -> String
    ) -> some View {
        let top = max(rested, short, 1)
        return VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(title)
                .font(SleepDetailFont.rowTitle)
                .foregroundStyle(GravityColor.textSecondary)
            comparisonBar("≥ 7 h", value: rested, share: rested / top, opacity: 1, format: format)
            comparisonBar("< 7 h", value: short, share: short / top, opacity: 0.55, format: format)
        }
    }

    private func comparisonBar(
        _ label: String,
        value: Double,
        share: Double,
        opacity: Double,
        format: (Double) -> String
    ) -> some View {
        HStack(spacing: GravitySpacing.xSmall) {
            Text(label)
                .font(.gravity(.caption))
                .foregroundStyle(GravityColor.textTertiary)
                .frame(width: 40, alignment: .leading)
            GoalBar(share: share, color: GravityColor.Data.strength.opacity(opacity))
            Text(format(value))
                .font(SleepDetailFont.value)
                .frame(width: 76, alignment: .trailing)
        }
    }

    // MARK: - Hilfen

    private func average(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(max(values.count, 1))
    }

    /// Volumen kurz in Tonnen, z. B. `18,2 t`.
    private func volumeText(_ kilograms: Double) -> String {
        "\(GravityFormat.number(kilograms / 1_000, maxFractionDigits: 1)) t"
    }
}

// MARK: - Drei Verläufe

extension SleepDetailView {
    /// Schlafdauer, Einschlafzeit und Trainingsvolumen untereinander auf derselben Zeitachse.
    private func timelinePanel(_ shown: [SleepNight], digests: [WorkoutDigest], interval: DateInterval) -> some View {
        GravityPanel("Schlaf und Training im Verlauf") {
            timelineBlock(String(localized: "Schlafdauer"), color: GravityColor.Data.sleep) {
                durationLine(shown, interval: interval)
            }
            timelineBlock(String(localized: "Einschlafzeit"), color: GravityColor.Data.sleep) {
                bedtimeLine(shown, interval: interval)
            }
            timelineBlock(String(localized: "Trainingsvolumen"), color: GravityColor.Data.strength) {
                volumeBars(digests, interval: interval)
            }
        }
    }

    private func durationLine(_ shown: [SleepNight], interval: DateInterval) -> some View {
        Chart(shown, id: \.end) { night in
            LineMark(x: .value("Nacht", night.end, unit: .day), y: .value("Stunden", night.asleep / 3_600))
                .foregroundStyle(GravityColor.Data.sleep)
                .interpolationMethod(.monotone)
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel { Text("\(value.as(Int.self) ?? 0) h") }
            }
        }
    }

    /// Einschlafzeit je Nacht. Später eingeschlafen steht weiter unten, wie auf einer Uhr von oben nach unten.
    ///
    /// Dafür wird die Uhrzeit negativ aufgetragen: Eine umgedrehte Range (`upper...lower`) stürzt ab.
    private func bedtimeLine(_ shown: [SleepNight], interval: DateInterval) -> some View {
        let bedtimes = shown.map { SleepRegularity.secondsSinceNoon($0.start, calendar: calendar) / 3_600 }
        let earliest = ((bedtimes.min() ?? 10) - 0.5).rounded(.down)
        let latest = max(((bedtimes.max() ?? 13) + 0.5).rounded(.up), earliest + 1)
        return Chart(shown, id: \.end) { night in
            let bedtime = -SleepRegularity.secondsSinceNoon(night.start, calendar: calendar) / 3_600
            LineMark(x: .value("Nacht", night.end, unit: .day), y: .value("Uhrzeit", bedtime))
                .foregroundStyle(GravityColor.Data.sleep)
            PointMark(x: .value("Nacht", night.end, unit: .day), y: .value("Uhrzeit", bedtime))
                .foregroundStyle(GravityColor.Data.sleep)
                .symbolSize(16)
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartYScale(domain: -latest...(-earliest))
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel { Text(SleepText.clock(sinceNoon: -(value.as(Double.self) ?? 0) * 3_600)) }
            }
        }
    }

    private func volumeBars(_ digests: [WorkoutDigest], interval: DateInterval) -> some View {
        let volume = DetailChartPoint.summed(digests.map { DetailChartPoint(date: $0.startedAt, value: $0.volume / 1_000) }, by: .day)
        return Chart(volume) { point in
            BarMark(x: .value("Tag", point.date, unit: .day), y: .value("Tonnen", point.value))
                .foregroundStyle(GravityColor.Data.strength)
                .cornerRadius(3)
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel { Text("\(GravityFormat.number(value.as(Double.self) ?? 0, maxFractionDigits: 0)) t") }
            }
        }
    }

    private func timelineBlock<Content: View>(_ title: String, color: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(title)
                .font(GravityFont.metricLabel)
                .foregroundStyle(color)
            content().frame(height: 110)
        }
        .padding(.vertical, GravitySpacing.xxSmall)
    }
}

/// Schriften der Schlaf-Detailseite mit ausdrücklichem Typ. Manche Xcode-Versionen wählen bei
/// `.font(.gravity(.subheadline))` sonst fälschlich `gravity(size:)` und brechen den Build ab.
private enum SleepDetailFont {
    static let note: Font = Font.gravity(Font.TextStyle.subheadline)
    static let rowTitle: Font = Font.gravity(Font.TextStyle.subheadline, weight: .medium)
    static let value: Font = Font.gravity(Font.TextStyle.subheadline, weight: .semibold).monospacedDigit()
}

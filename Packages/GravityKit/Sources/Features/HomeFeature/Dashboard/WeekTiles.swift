import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import SwiftUI

// Kacheln im Stil von Bevels Wochenvergleich: aufsummierte Linie der letzten 7 Tage gegen die 7 Tage davor.

/// Aufsummierte Werte der letzten 7 Tage (heute rechts) gegen die 7 Tage davor.
@MainActor
struct WeekProgress {
    let current: [Double]
    let previous: [Double]

    init(_ data: DashboardData, entries: [DatedValue]) {
        let weeks = data.cumulativeWeeks(entries)
        current = weeks.current
        previous = weeks.previous
    }

    var total: Double {
        current.last ?? 0
    }

    /// Veränderung gegenüber den 7 Tagen davor; `nil` ohne Wert dort.
    var change: Double? {
        guard !current.isEmpty, current.count <= previous.count else { return nil }
        return Comparison.change(total, from: previous[current.count - 1])
    }

    /// Veränderung als Pille neben dem Wert, z. B. „▲ 12 %“ in Grün.
    var trend: MetricTrend? {
        guard let change else { return nil }
        let direction: MetricTrend.Direction = abs(change) < 0.005 ? .unchanged : (change > 0 ? .increase : .decrease)
        return MetricTrend(
            text: DashboardFormat.percentChange(change),
            direction: direction,
            isImprovement: direction == .unchanged ? nil : change > 0
        )
    }

    /// Wert der 7 Tage davor bis zum selben Tag, also das Ende der grauen Linie; `nil` ohne Vergleich.
    var previousTotal: Double? {
        guard change != nil else { return nil }
        return previous[current.count - 1]
    }

    /// Unterzeile (Design-Review 15.12.2026, Variante 4C): der echte Vorwert („davor 530 kg“) erklärt die graue Linie
    /// und gibt eine Zahl; ohne Vergleich der Zeitraum.
    func subtitle(fallback: String, format: (Double) -> String) -> String {
        guard let previousTotal else { return fallback }
        return String(localized: "davor \(format(previousTotal))")
    }

    @ViewBuilder
    func chart(color: Color) -> some View {
        if total == 0, (previous.last ?? 0) == 0 {
            TileChartHint("In 7 Tagen noch nichts")
        } else {
            MiniLineChart(values: current, comparison: previous, color: color)
        }
    }
}

// MARK: - Kraft

/// Arbeitssätze dieser Woche gegen die Vorwoche.
struct TotalSetsTile: DashboardTile {
    let id = "totalSets"
    let title = "Gesamt-Sätze"
    let section = DashboardSection.strength
    let summary = "Alle Arbeitssätze der letzten 7 Tage, Tag für Tag aufsummiert. Die graue Linie sind die 7 Tage davor."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.muscleVolume)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let progress = WeekProgress(data, entries: data.analytics.digests.map {
            DatedValue(date: $0.startedAt, value: Double($0.workingSets))
        })
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.count(Int(progress.total), "Satz", "Sätze"),
            subtitle: progress.subtitle(fallback: "Letzte 7 Tage") { GravityFormat.count(Int($0), "Satz", "Sätze") },
            subtitleColor: GravityColor.textSecondary,
            accent: GravityColor.Data.strength,
            change: progress.trend
        ) {
            progress.chart(color: GravityColor.Data.strength)
        })
    }
}

/// Neue Bestleistungen dieses Monats (AN-02).
struct RecordsTile: DashboardTile {
    let id = "records"
    let title = "Bestleistungen"
    let section = DashboardSection.strength
    let summary = "Neue Rekorde bei Gewicht, Wiederholungen oder geschätztem 1RM in diesem Monat. "
        + "Die Balken zeigen die letzten 8 Wochen."

    func makeView(_ data: DashboardData) -> AnyView {
        let month = data.analytics.stats(in: data.analytics.month(containing: data.now))
        let weeks = data.analytics.weeklyValues(weeks: 8, now: data.now) { Double(PeriodStats($0).personalRecords) }
        return AnyView(GravityTile(
            title: title,
            value: "\(month.personalRecords)",
            subtitle: month.personalRecords > 0 ? "Neu in diesem Monat" : "Diesen Monat noch keine",
            accent: GravityColor.Data.records,
            showsDisclosure: false
        ) {
            if weeks.allSatisfy({ $0 == 0 }) {
                TileChartHint("Rekorde erscheinen nach dem Training")
            } else {
                MiniBarChart(values: weeks, color: GravityColor.Data.records)
            }
        })
    }
}

/// Verteilung der Sätze auf Push, Pull und Beine in den letzten vier Wochen.
struct SplitBalanceTile: DashboardTile {
    let id = "splitBalance"
    let title = "Muskel-Balance"
    let section = DashboardSection.strength
    let summary = "Wie sich deine Arbeitssätze der letzten 4 Wochen auf Push (Brust, Schulter, Trizeps), "
        + "Pull (Rücken, Bizeps) und Beine verteilen. Hauptmuskel zählt 1, Hilfsmuskel 0,5."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.muscleVolume)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let interval = DateInterval(start: data.now.addingTimeInterval(-28 * 86_400), end: data.now)
        let balance = SplitBalance(setsPerMuscle: data.analytics.stats(in: interval).setsPerMuscle)
        let patterns: [(MovementPattern, Color)] = [
            (.push, GravityColor.Data.strength),
            (.pull, GravityColor.Data.cardio),
            (.legs, GravityColor.Data.body),
        ]
        guard let ratio = balance.pushPullRatio else {
            return AnyView(pending(balance))
        }
        return AnyView(GravityTile(
            title: title,
            value: "\(GravityFormat.number(ratio, maxFractionDigits: 1)) : 1",
            subtitle: "Push zu Pull · 4 Wochen",
            accent: GravityColor.Data.strength
        ) {
            MiniShareBars(patterns.map { pattern, color in
                MiniShareBars.Share(title: pattern.title, fraction: balance.share(of: pattern), color: color)
            })
        })
    }

    /// Ohne Verhältnis (Variante 5C): sagt, welche Seite noch fehlt.
    private func pending(_ balance: SplitBalance) -> PendingTile {
        guard balance.total > 0 else {
            return PendingTile(title: title, headline: "Nach dem 1. Training", detail: "Push, Pull und Beine im Vergleich", progress: 0)
        }
        let noPush = balance.share(of: .push) == 0
        let noPull = balance.share(of: .pull) == 0
        let headline = switch (noPush, noPull) {
        case (true, true): String(localized: "Noch kein Push und Pull")
        case (_, true): String(localized: "Noch kein Pull")
        default: String(localized: "Noch kein Push")
        }
        return PendingTile(
            title: title,
            headline: headline,
            detail: "dann siehst du Push zu Pull",
            progress: 0.5
        )
    }
}

// MARK: - Regelmäßigkeit

/// Trainingszeit dieser Woche gegen die Vorwoche (Bevel „Aktive Dauer“).
struct ActiveDurationTile: DashboardTile {
    let id = "activeDuration"
    let title = "Aktive Dauer"
    let section = DashboardSection.consistency
    let summary = "Summe deiner Trainingszeit der letzten 7 Tage, Tag für Tag aufsummiert. Die graue Linie sind die 7 Tage davor."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.trainingTime)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let progress = WeekProgress(data, entries: data.analytics.digests.map {
            DatedValue(date: $0.startedAt, value: $0.duration)
        })
        return AnyView(GravityTile(
            title: title,
            value: progress.total > 0 ? GravityFormat.duration(progress.total) : "–",
            subtitle: progress.subtitle(fallback: "Letzte 7 Tage") { GravityFormat.duration($0) },
            subtitleColor: GravityColor.textSecondary,
            accent: GravityColor.Data.cardio,
            change: progress.trend
        ) {
            progress.chart(color: GravityColor.Data.cardio)
        })
    }
}

import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import RecoveryEngine
import StrengthEngine
import SwiftUI

/// Alle verfügbaren Kacheln. Neue Kacheln hier eintragen (AN-01).
@MainActor
enum DashboardTiles {
    static let all: [any DashboardTile] = [
        ReadinessTile(),
        VolumeTile(),
        TotalSetsTile(),
        OneRepMaxTile(),
        RelativeStrengthTile(),
        RecordsTile(),
        SessionScoreTile(),
        MuscleVolumeTile(),
        SplitBalanceTile(),
        WeeklyGoalTile(),
        StreakTile(),
        MilestonesTile(),
        ActiveDurationTile(),
        TrainingTimeTile(),
        ComparisonTile(),
        BodyWeightTile(),
        RecoveryTile(),
        CardioTile(),
        ActiveEnergyTile(),
        VO2MaxTile(),
        RestingHeartRateTile(),
        HeartRateZonesTile(),
        NutritionTile(),
        SleepTile(),
        SleepRegularityTile(),
    ]
}

// MARK: - Kraft

/// Wochenvolumen, Tag für Tag aufsummiert, gegen die Vorwoche (AN-06, Bevel „Gesamtvolumen“).
struct VolumeTile: DashboardTile {
    let id = "volume"
    let title = "Volumen"
    let section = DashboardSection.strength
    let summary = "Summe aus Gewicht × Wiederholungen aller Arbeitssätze der letzten 7 Tage, Tag für Tag aufsummiert. "
        + "Die graue Linie sind die 7 Tage davor."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.weeklyReview)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let progress = WeekProgress(data, entries: data.analytics.digests.map { DatedValue(date: $0.startedAt, value: $0.volume) })
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.volume(progress.total),
            subtitle: progress.subtitle(fallback: "Letzte 7 Tage") { GravityFormat.volume($0) },
            subtitleColor: GravityColor.textSecondary,
            accent: GravityColor.Data.strength,
            change: progress.trend
        ) {
            progress.chart(color: GravityColor.Data.strength)
        })
    }
}

/// Geschätztes 1RM der meisttrainierten Übung (AN-02).
struct OneRepMaxTile: DashboardTile {
    let id = "oneRepMax"
    let title = "1RM"
    let section = DashboardSection.strength
    let summary = "Geschätztes Maximalgewicht für eine Wiederholung bei deiner häufigsten Übung der letzten 8 Wochen. "
        + "Die gestrichelte Linie ist dein bisheriger Bestwert."

    /// Die Übung mit den meisten Einheiten der letzten acht Wochen.
    private func topExercise(_ data: DashboardData) -> Exercise? {
        let start = data.now.addingTimeInterval(-56 * 86_400)
        let counts = data.analytics.workouts
            .filter { $0.startedAt >= start }
            .flatMap(\.orderedExercises)
            .filter { $0.exercise?.kind == .weightReps && !$0.loggedSets.isEmpty }
            .compactMap(\.exercise)
            .reduce(into: [UUID: (Exercise, Int)]()) { result, exercise in
                result[exercise.id] = (exercise, (result[exercise.id]?.1 ?? 0) + 1)
            }
        return counts.values.max { $0.1 < $1.1 }?.0
    }

    func destination(_ data: DashboardData) -> DashboardDestination? {
        topExercise(data).map { .action(.openExercise($0.id)) }
    }

    func makeView(_ data: DashboardData) -> AnyView {
        guard let exercise = topExercise(data) else {
            return AnyView(PendingTile(
                title: "Geschätztes 1RM",
                headline: "Nach dem 1. Training",
                detail: "mit Gewicht und Wiederholungen",
                progress: 0
            ))
        }
        let series = ExerciseHistory(exercise: exercise).oneRepMaxSeries.map(\.value)
        let best = series.dropLast().max()
        let isRecord = (series.last ?? 0) > (best ?? .infinity)
        // Übungsname als Untertitel statt im Titel: Lange Namen würden den Titel abschneiden.
        return AnyView(GravityTile(
            title: "Geschätztes 1RM",
            value: series.last.map { GravityFormat.weight($0.rounded()) } ?? "–",
            subtitle: isRecord ? "Neuer Bestwert · \(exercise.name)" : exercise.name,
            subtitleColor: isRecord ? GravityColor.warning : nil,
            accent: GravityColor.strength
        ) {
            if series.count < 2 {
                TileChartHint("Verlauf ab dem 2. Training")
            } else {
                MiniLineChart(
                    values: Array(series.suffix(12)),
                    comparison: best.map { Array(repeating: $0, count: min(series.count, 12)) } ?? [],
                    color: GravityColor.strength
                )
            }
        })
    }
}

/// Session-Score des letzten Trainings (AN-08).
struct SessionScoreTile: DashboardTile {
    let id = "sessionScore"
    let title = "Session-Score"
    let section = DashboardSection.strength
    let summary = "0 bis 100 für dein letztes Training: Volumen im Vergleich zu den letzten gleichen Trainings (40 %), "
        + "erledigte Plan-Sätze (25 %), Bestleistungen (25 %) und Regelmäßigkeit in der Woche (10 %)."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        data.analytics.digests.last.map { .action(.openWorkout($0.id)) }
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let scores = data.analytics.digests.suffix(8).compactMap {
            data.analytics.sessionScore(for: $0.id, weeklyTarget: data.weeklyTarget).map { Double($0) }
        }
        guard let last = scores.last else {
            return AnyView(PendingTile(title: title, headline: "Nach dem 1. Training", detail: "0 bis 100 je Training", progress: 0))
        }
        // Skala und Bezug stehen direkt dabei; die Bewertung in Worten zeigt die Trainingsseite mit Erklärung.
        // Mit nur einem Training zeigt ein Balken den Wert auf der Skala, damit die Kachel nicht leer ist (Variante 3B).
        return AnyView(GravityTile(
            title: title,
            value: "\(Int(last)) / 100",
            subtitle: "Letztes Training",
            accent: GravityColor.Data.strength
        ) {
            if scores.count < 2 {
                VStack {
                    Spacer()
                    MiniProgressBar(fraction: last / 100, color: GravityColor.Data.strength)
                }
            } else {
                MiniBarChart(values: scores, color: GravityColor.Data.strength)
            }
        })
    }
}

/// Arbeitssätze je Muskel in dieser Woche (AN-04).
struct MuscleVolumeTile: DashboardTile {
    let id = "muscleVolume"
    let title = "Sätze pro Muskel"
    let section = DashboardSection.strength
    let summary = "Muskel mit den meisten Arbeitssätzen diese Woche. Hauptmuskel zählt 1, Hilfsmuskel 0,5."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.muscleVolume)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let sets = PeriodStats(data.analytics.digests(in: data.thisWeek)).setsPerMuscle
        let top = sets.max { $0.value < $1.value }
        return AnyView(GravityTile(
            title: title,
            value: top.map { "\(GravityFormat.number($0.value, maxFractionDigits: 1))" } ?? "–",
            subtitle: top.map { "\($0.key.displayName) diese Woche" } ?? "Diese Woche noch nichts",
            accent: GravityColor.strength
        ) {
            MiniBarChart(values: sets.values.sorted(by: >).prefix(8).map { $0 }, color: GravityColor.strength)
        })
    }
}

// MARK: - Regelmäßigkeit

/// Trainingstage diese Woche gegen das Wochenziel (AN-05). Gleiche Zahl wie im Kopfbereich.
struct WeeklyGoalTile: DashboardTile {
    let id = "weeklyGoal"
    let title = "Trainingstage"
    let section = DashboardSection.consistency
    let summary = "Trainings diese Woche im Vergleich zu deinem Wochenziel."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.calendar)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let progress = data.weeklyGoal
        return AnyView(GravityTile(
            title: title,
            value: progress.surplus > 0 ? "\(progress.days)" : "\(progress.days) / \(progress.target)",
            subtitle: WeeklyGoalText.status(progress),
            subtitleColor: progress.isReached ? GravityColor.Status.success : nil,
            accent: GravityColor.Data.strength
        ) {
            VStack {
                Spacer()
                MiniProgressBar(fraction: progress.fraction, color: GravityColor.Data.strength)
            }
        })
    }
}

/// Streak in Wochen mit erreichtem Ziel (AN-05).
struct StreakTile: DashboardTile {
    let id = "streak"
    let title = "Streak"
    let section = DashboardSection.consistency
    let summary = "Wochen in Folge, in denen du dein Wochenziel erreicht hast."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.calendar)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let streak = data.streaks
        let calendar = data.analytics.calendar
        let weeks = data.analytics.weeklyValues(weeks: 8, now: data.now) { Double(PeriodStats($0, calendar: calendar).trainingDays) }
        return AnyView(GravityTile(
            title: title,
            value: streak.current == 1 ? "1 Woche" : "\(streak.current) Wochen",
            subtitle: streak.longest == 1 ? "Längste: 1 Woche" : "Längste: \(streak.longest) Wochen",
            accent: GravityColor.warning
        ) {
            MiniBarChart(values: weeks, color: GravityColor.warning)
        })
    }
}

/// Durchschnittliche Dauer eines Trainings im Monat (AN-07). Die Summe steht in der Detailansicht und im Verlauf.
struct TrainingTimeTile: DashboardTile {
    let id = "trainingTime"
    let title = "Trainingszeit"
    let section = DashboardSection.consistency
    let summary = "Durchschnittliche Dauer eines Trainings in diesem Monat."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.trainingTime)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let month = data.analytics.stats(in: data.analytics.month(containing: data.now))
        let durations = data.analytics.digests.suffix(10).map { $0.duration / 60 }
        guard month.workouts > 0 else {
            return AnyView(PendingTile(title: title, headline: "Diesen Monat noch keins", detail: "Ø Dauer je Training", progress: 0))
        }
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.duration(month.averageDuration),
            subtitle: "Ø je Training im Monat",
            accent: GravityColor.cardio
        ) {
            MiniBarChart(values: durations, color: GravityColor.cardio)
        })
    }
}

/// Dieser Monat gegen den Vormonat (AN-09).
struct ComparisonTile: DashboardTile {
    let id = "comparison"
    let title = "Vergleich"
    let section = DashboardSection.consistency
    let summary = "Volumen dieses Monats im Vergleich zum Vormonat."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.comparison)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let period = ComparisonPeriod.month
        let comparison = period.comparison(in: data.analytics, now: data.now)
        guard let change = comparison.volumeChange else {
            return AnyView(pending(comparison, data: data))
        }
        return AnyView(GravityTile(
            title: title,
            value: DashboardFormat.percentChange(change),
            subtitle: "Volumen zum Vormonat",
            subtitleColor: DashboardFormat.changeColor(change),
            accent: GravityColor.strength
        ) {
            MiniBarChart(values: [comparison.previous.volume, comparison.current.volume], color: GravityColor.strength)
        })
    }

    /// Warum es noch keinen Vergleich gibt (Variante 5C): ohne Volumen im Vormonat ab dem nächsten Monat,
    /// der Balken zeigt, wie weit der laufende Monat schon ist.
    private func pending(_ comparison: Comparison, data: DashboardData) -> PendingTile {
        guard comparison.current.volume > 0 else {
            return PendingTile(title: title, headline: "Nach dem 1. Training", detail: "Monat gegen Vormonat", progress: 0)
        }
        let month = data.analytics.month(containing: data.now)
        let elapsed = data.now.timeIntervalSince(month.start) / max(month.duration, 1)
        let name = month.end.formatted(.dateTime.day().month(.wide).locale(GravityFormat.locale))
        return PendingTile(title: title, headline: String(localized: "Ab \(name)"), detail: "Monat gegen Vormonat", progress: elapsed)
    }
}

// MARK: - Körper

/// Körpergewicht: großer Wert = letzte Messung, Linie = 7-Tage-Trend (AN-11).
struct BodyWeightTile: DashboardTile {
    let id = "bodyWeight"
    let title = "Gewicht"
    let section = DashboardSection.body
    let summary = "Dein zuletzt gemessenes Körpergewicht, der geglättete Trend und die Veränderung in 30 Tagen."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .action(.openBody)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let trend = BodyWeightTrend()
        let smoothed = trend.smoothed(data.bodyWeights)
        let change = trend.change(data.bodyWeights, overDays: 30)
        let latest = BodyWeightTrend.latest(data.bodyWeights)
        let unit = GravityUnits.weight
        return AnyView(GravityTile(
            title: title,
            value: latest.map { GravityFormat.weight(($0.value * 10).rounded() / 10) } ?? "–",
            subtitle: change.map { "\(DashboardFormat.signed($0 * unit.perKilogram)) \(unit.symbol) in 30 Tagen" } ?? "Ø 7 Tage",
            accent: GravityColor.body
        ) {
            if smoothed.count < 2 {
                TileChartHint("Verlauf ab dem 2. Wert")
            } else {
                MiniLineChart(values: smoothed.suffix(20).map(\.value), color: GravityColor.body)
            }
        })
    }
}

/// Am wenigsten erholter Muskel (BO-03).
struct RecoveryTile: DashboardTile {
    let id = "recovery"
    let title = "Regeneration"
    let section = DashboardSection.body
    let summary = "Regeneration des Muskels, der sich am wenigsten erholt hat."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .action(.openBody)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let start = data.now.addingTimeInterval(-14 * 86_400)
        let recent = data.analytics.workouts.filter { $0.startedAt >= start }
        let status = RecoveryModel().status(stimuli: MuscleStatus.stimuli(from: recent), now: data.now)
        let lowest = status.min { $0.value.percent < $1.value.percent }
        let percent = lowest?.value.percent ?? 100
        let subtitle: String? = percent >= 100 ? "Alles erholt" : lowest.map { $0.key.displayName }
        return AnyView(GravityTile(
            title: title,
            value: "\(Int(percent.rounded())) %",
            subtitle: subtitle,
            accent: GravityColor.recovery
        ) {
            VStack {
                Spacer()
                MiniProgressBar(fraction: percent / 100, color: GravityColor.recovery(percent: percent), height: 6)
            }
        })
    }
}

// MARK: - Cardio

/// Cardio-Minuten und Distanz der Woche (AN-10).
struct CardioTile: DashboardTile {
    let id = "cardio"
    let title = "Cardio"
    let section = DashboardSection.cardio
    let summary = "Cardio-Minuten und Distanz dieser Woche."

    func makeView(_ data: DashboardData) -> AnyView {
        let week = data.analytics.cardioTotals(in: data.thisWeek)
        let minutes = (0..<8).reversed().map { offset -> Double in
            let date = data.analytics.calendar.date(byAdding: .weekOfYear, value: -offset, to: data.now) ?? data.now
            return data.analytics.cardioTotals(in: data.analytics.week(containing: date)).seconds / 60
        }
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.duration(week.seconds),
            subtitle: week.meters > 0 ? "\(GravityFormat.distance(week.meters)) diese Woche" : "Diese Woche",
            accent: GravityColor.cardio,
            showsDisclosure: false
        ) {
            MiniBarChart(values: minutes, color: GravityColor.cardio)
        })
    }
}

// MARK: - Formatierung

enum DashboardFormat {
    /// Relative Veränderung, z. B. `+8 %`.
    static func percentChange(_ fraction: Double) -> String {
        "\(signed(fraction * 100, digits: 0)) %"
    }

    static func signed(_ value: Double, digits: Int = 1) -> String {
        let sign = value > 0 ? "+" : value < 0 ? "−" : "±"
        return sign + GravityFormat.number(abs(value), maxFractionDigits: digits)
    }

    static func changeColor(_ fraction: Double) -> Color {
        fraction >= 0 ? GravityColor.recovery : GravityColor.textSecondary
    }
}

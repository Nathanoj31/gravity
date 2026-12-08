import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

// Herz & Fitness: Werte aus Apple Health (Apple Watch). Ohne Health-Abgleich zeigen die Kacheln,
// wo man ihn einschaltet, statt leer zu bleiben.

/// Gemeinsame Texte und Hilfen der Health-Kacheln.
@MainActor
enum FitnessTileSupport {
    static let missingHealth = "Apple Health in den Einstellungen verbinden"

    /// Platzhalter-Kachel, solange Health nicht verbunden ist oder noch lädt.
    static func placeholder(title: String, accent: Color) -> AnyView {
        AnyView(GravityTile(title: title, value: "–", subtitle: missingHealth, accent: accent, showsDisclosure: false))
    }

    /// Letzte `days` Tage eines Tageswerts, älteste zuerst.
    static func recent(_ readings: [HealthReading], days: Int, now: Date) -> [HealthReading] {
        let start = now.addingTimeInterval(-Double(days) * 86_400)
        return readings.filter { $0.date >= start }
    }
}

/// Aktive Energie der Trainings dieser Woche gegen die Vorwoche (Bevel „Aktive Energie“).
struct ActiveEnergyTile: DashboardTile {
    let id = "activeEnergy"
    let title = "Aktive Energie"
    let section = DashboardSection.fitness
    let summary = "Kalorien, die Apple Health während deiner Trainings der letzten 7 Tage misst, Tag für Tag aufsummiert. "
        + "Die graue Linie sind die 7 Tage davor."

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.energy)
        }
        let entries = data.analytics.allWorkouts.compactMap { workout in
            fitness.workoutEnergy[workout.id].map { DatedValue(date: workout.startedAt, value: $0) }
        }
        let progress = WeekProgress(data, entries: entries)
        return AnyView(GravityTile(
            title: title,
            value: "\(GravityFormat.number(progress.total.rounded(), maxFractionDigits: 0)) kcal",
            subtitle: progress.subtitle(fallback: "Letzte 7 Tage"),
            subtitleColor: progress.change.map(DashboardFormat.changeColor),
            accent: GravityColor.Data.energy,
            showsDisclosure: false
        ) {
            progress.chart(color: GravityColor.Data.energy)
        })
    }
}

/// VO₂max mit Einstufung nach Alter und Geschlecht (Bevel „VO₂ max“).
struct VO2MaxTile: DashboardTile {
    let id = "vo2Max"
    let title = "VO₂max"
    let section = DashboardSection.fitness
    let summary = "Deine maximale Sauerstoffaufnahme aus Apple Health, eingestuft nach Alter und Geschlecht. "
        + "Die Apple Watch schätzt sie bei Läufen und Spaziergängen draußen."

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.cardio)
        }
        let recent = FitnessTileSupport.recent(fitness.vo2Max, days: 90, now: data.now)
        guard let latest = recent.last else {
            return AnyView(GravityTile(
                title: title, value: "–", subtitle: "Noch kein Wert in Health", accent: GravityColor.Data.cardio, showsDisclosure: false
            ))
        }
        let rating = VO2MaxRating.rating(
            latest.value,
            age: fitness.profile.age(at: data.now),
            sex: fitness.profile.sex
        )
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.number(latest.value, maxFractionDigits: 1),
            subtitle: rating.title,
            subtitleColor: FitnessTileColor.rating(rating),
            accent: GravityColor.Data.cardio,
            showsDisclosure: false
        ) {
            if recent.count < 2 {
                TileChartHint("Verlauf ab dem 2. Wert")
            } else {
                MiniLineChart(values: recent.map(\.value), color: GravityColor.Data.cardio)
            }
        })
    }
}

/// Ruhepuls der letzten 30 Tage (Bevel „Herzfrequenz in Ruhe“).
struct RestingHeartRateTile: DashboardTile {
    let id = "restingHeartRate"
    let title = "Ruhepuls"
    let section = DashboardSection.fitness
    let summary = "Dein Ruhepuls aus Apple Health über die letzten 30 Tage. Ein sinkender Ruhepuls zeigt meist bessere Ausdauer."

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.heartRate)
        }
        let recent = FitnessTileSupport.recent(fitness.restingHeartRate, days: 30, now: data.now)
        guard let latest = recent.last else {
            return AnyView(GravityTile(
                title: title, value: "–", subtitle: "Noch kein Wert in Health", accent: GravityColor.Data.heartRate, showsDisclosure: false
            ))
        }
        let rating = RestingHeartRateRating.rating(latest.value)
        return AnyView(GravityTile(
            title: title,
            value: "\(Int(latest.value.rounded())) bpm",
            subtitle: RestingHeartRateRating.title(rating),
            subtitleColor: FitnessTileColor.rating(rating),
            accent: GravityColor.Data.heartRate,
            showsDisclosure: false
        ) {
            if recent.count < 2 {
                TileChartHint("Verlauf ab dem 2. Wert")
            } else {
                MiniLineChart(values: recent.map(\.value), color: GravityColor.Data.heartRate)
            }
        })
    }
}

/// Zeit in den Pulszonen während der Trainings dieser Woche (Bevel „Herzfrequenzzonen“).
struct HeartRateZonesTile: DashboardTile {
    let id = "heartRateZones"
    let title = "Pulszonen"
    let section = DashboardSection.fitness
    let summary = "Wie lange du in den Trainings dieser Woche in Zone 1 bis 5 warst. Die Zonen sind Anteile deiner "
        + "maximalen Herzfrequenz (208 − 0,7 × Alter): ab 50, 60, 70, 80 und 90 %."

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.heartRate)
        }
        let week = data.thisWeek
        let samples = data.analytics.allWorkouts
            .filter { week.contains($0.startedAt) }
            .compactMap { fitness.workoutHeartRates[$0.id] }
        let observed = fitness.workoutHeartRates.values.joined().map(\.value).max()
        let zones = HeartRateZones(maximumHeartRate: HeartRateZones.estimatedMaximum(
            age: fitness.profile.age(at: data.now),
            observedMaximum: observed
        ))
        let durations = samples.reduce(into: Array(repeating: TimeInterval(0), count: HeartRateZones.lowerBounds.count)) { result, workout in
            for (index, seconds) in zones.durations(workout).enumerated() {
                result[index] += seconds
            }
        }
        guard let dominant = HeartRateZones.dominantZone(durations) else {
            return AnyView(GravityTile(
                title: title, value: "–", subtitle: "Diese Woche kein Puls im Training", accent: GravityColor.Data.heartRate,
                showsDisclosure: false
            ))
        }
        let zoneColors = GravityColor.Data.heartRateZones
        return AnyView(GravityTile(
            title: title,
            value: "Zone \(dominant)",
            subtitle: "\(GravityFormat.duration(durations[dominant - 1])) diese Woche",
            subtitleColor: zoneColors[dominant - 1],
            accent: GravityColor.Data.heartRate,
            showsDisclosure: false
        ) {
            MiniColumnChart(values: durations, colors: zoneColors)
        })
    }
}

/// Farben für Einstufungen wie bei Bevel: gut grün, durchschnittlich Amber, schwach Orange-Rot.
enum FitnessTileColor {
    static func rating(_ rating: FitnessRating) -> Color {
        switch rating {
        case .high, .aboveAverage: GravityColor.Status.success
        case .average: GravityColor.Status.warning
        case .belowAverage, .low: GravityColor.Status.alert
        }
    }
}

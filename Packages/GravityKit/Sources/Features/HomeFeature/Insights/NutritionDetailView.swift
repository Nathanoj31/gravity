import DesignSystem
import Domain
import Foundation
import SwiftUI

/// Protein und Kalorien aus Apple Health je Tag gegen die Tagesziele.
struct NutritionDetailView: View {
    let protein: [HealthReading]
    let energy: [HealthReading]
    let proteinGoal: Double
    let energyGoal: Double
    /// Letztes Körpergewicht in kg für „Protein je kg“.
    let bodyWeight: Double?

    @State private var range = TimeRangeSelection(range: .week)
    @State private var metric = Metric.protein.rawValue

    private enum Metric: String {
        case protein
        case energy
    }

    var body: some View {
        let interval = range.interval()
        let shownProtein = protein.filter { interval.contains($0.date) }
        let shownEnergy = energy.filter { interval.contains($0.date) }
        let selected = Metric(rawValue: metric) ?? .protein
        let readings = selected == .protein ? shownProtein : shownEnergy
        let goal = selected == .protein ? proteinGoal : energyGoal
        let reached = readings.filter { $0.value >= goal }.count
        DetailScreen("Ernährung") {
            DetailHeader(
                value: readings.isEmpty ? "–" : GravityFormat.number(average(readings).rounded(), maxFractionDigits: 0),
                unit: selected == .protein ? "g" : "kcal",
                caption: String(localized: "Ø pro Tag · \(GravityFormat.dateRange(interval))"),
                rating: readings.isEmpty ? nil : String(localized: "Ziel an \(reached) von \(readings.count) Tagen"),
                ratingColor: selected == .protein ? GravityColor.Data.protein : GravityColor.Data.energy
            )
            MetricStrip(
                items: [
                    MetricItem(
                        id: Metric.protein.rawValue,
                        title: String(localized: "Protein"),
                        value: shownProtein.isEmpty ? "–" : "\(GravityFormat.number(average(shownProtein).rounded(), maxFractionDigits: 0)) g"
                    ),
                    MetricItem(
                        id: Metric.energy.rawValue,
                        title: String(localized: "Kalorien"),
                        value: shownEnergy.isEmpty ? "–" : "\(GravityFormat.number(average(shownEnergy).rounded(), maxFractionDigits: 0)) kcal"
                    ),
                ],
                selection: $metric
            )
            DetailChart(
                points: readings.map { DetailChartPoint(date: $0.date, value: $0.value) },
                style: .bar,
                color: selected == .protein ? GravityColor.Data.protein : GravityColor.Data.energy,
                domain: interval,
                bucket: .day,
                averageTitle: "Ø"
            ) { GravityFormat.number($0, maxFractionDigits: 0) }
            .frame(height: 220)
            TimeRangeBar(selection: $range, ranges: [.week, .month, .quarter])
        } content: {
            GravityPanel(
                "Tagesziele",
                footer: "Werte aus Apple Health, z. B. aus einer Ernährungs-App. Ziele änderst du in den Einstellungen unter Apple Health."
            ) {
                PanelRow(
                    String(localized: "Protein"),
                    value: "\(GravityFormat.number(proteinGoal, maxFractionDigits: 0)) g",
                    systemImage: "fork.knife",
                    color: GravityColor.Data.protein,
                    detail: proteinPerKilogram
                )
                PanelRow(
                    String(localized: "Kalorien"),
                    value: "\(GravityFormat.number(energyGoal, maxFractionDigits: 0)) kcal",
                    systemImage: "flame.fill",
                    color: GravityColor.Data.energy
                )
            }
        }
    }

    /// „Ziel = 1,5 g je kg“ bei bekanntem Körpergewicht.
    private var proteinPerKilogram: String? {
        guard let bodyWeight, bodyWeight > 0 else { return nil }
        return String(localized: "\(GravityFormat.number(proteinGoal / bodyWeight, maxFractionDigits: 2)) g je kg Körpergewicht")
    }

    private func average(_ readings: [HealthReading]) -> Double {
        readings.reduce(0) { $0 + $1.value } / Double(max(readings.count, 1))
    }
}

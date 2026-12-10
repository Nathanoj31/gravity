import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Seitenvergleich einer einseitigen Übung auf ihrer Detailseite (WO-08): welche Seite im Schnitt schwächer ist
/// und wie es in den letzten Trainings aussah.
struct SideBalancePanel: View {
    let history: ExerciseHistory

    var body: some View {
        let recent = history.sideDifferences()
        if !recent.isEmpty {
            GravityPanel(String(localized: "Seitenvergleich"), footer: footer(recent.map(\.difference))) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    PanelRow(
                        item.date.formatted(.dateTime.day().month(.abbreviated).locale(GravityFormat.locale)),
                        value: sides(item.difference),
                        detail: verdict(item.difference)
                    )
                }
            }
        }
    }

    private func sides(_ difference: SideDifference) -> String {
        "L \(amount(difference.left, difference.measure)) · R \(amount(difference.right, difference.measure))"
    }

    private func amount(_ value: Double, _ measure: SideDifference.Measure) -> String {
        switch measure {
        case .reps: "\(Int(value.rounded())) " + String(localized: "Wdh.")
        case .seconds: "\(Int(value.rounded())) s"
        case .strength: GravityFormat.weight(value)
        case .volume: GravityFormat.volume(value)
        }
    }

    private func verdict(_ difference: SideDifference) -> String {
        guard let weaker = difference.weakerSide else { return String(localized: "Gleich") }
        let side = weaker == .left ? String(localized: "Links") : String(localized: "Rechts")
        return String(localized: "\(side) \(Int(difference.percent.rounded())) % schwächer")
    }

    /// Durchschnitt mit Vorzeichen: positiv = rechts schwächer.
    private func footer(_ differences: [SideDifference]) -> String {
        let signed = differences.map { difference -> Double in
            guard let weaker = difference.weakerSide else { return 0 }
            return weaker == .right ? difference.percent : -difference.percent
        }
        let average = signed.reduce(0, +) / Double(max(signed.count, 1))
        let rounded = Int(abs(average).rounded())
        if rounded < 3 {
            return String(localized: "Beide Seiten sind im Schnitt etwa gleich stark.")
        }
        let side = average > 0 ? String(localized: "Rechts") : String(localized: "Links")
        let tip = rounded >= 10
            ? " " + String(localized: "Tipp: mit der schwächeren Seite beginnen und mit der stärkeren nur so viele Wdh. machen.")
            : ""
        return String(localized: "\(side) ist im Schnitt \(rounded) % schwächer.") + tip
    }
}

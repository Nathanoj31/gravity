import DesignSystem
import GymOccupancyService
import SwiftUI

/// Schlanke Stundenbalken für die Home-Zeile, gefärbt wie im Diagramm der Detailseite.
/// Die Höhe richtet sich nach der vollsten Stunde, damit kein leerer Raum über den Balken bleibt.
struct OccupancyBars: View {
    let week: GymWeekOccupancy
    let day: GymWeekday
    var now: Date = .now

    var body: some View {
        let slots = week.slots(on: day)
        let peak = CGFloat(max(slots.map(\.percentage).max() ?? 0, 1))
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(slots) { slot in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(OccupancyStyle.fill(for: week.phase(of: slot, on: day, now: now)))
                        .frame(height: max(2, proxy.size.height * CGFloat(slot.percentage) / peak))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Gemeinsame Farben der Auslastung für Home-Zeile und Detailseite.
///
/// Die Balken unterscheiden nur die Zeit (vorbei, jetzt, erwartet) in Abstufungen von Violett.
/// Grün bis Rot steht ausschließlich für die Einordnung von „Wenig los“ bis „Voll“.
enum OccupancyStyle {
    static let past = GravityColor.occupancy.opacity(0.3)
    static let current = GravityColor.occupancy
    static let expected = GravityColor.occupancy.opacity(0.6)

    static func fill(for phase: OccupancyPhase) -> Color {
        switch phase {
        case .past: past
        case .current: current
        case .upcoming, .typical: expected
        }
    }

    /// Farbe einer Einordnung: ruhig grün, normal violett, gut besucht orange, voll rot.
    static func color(for percentage: Int) -> Color {
        switch percentage {
        case ..<25: GravityColor.recovery
        case ..<50: GravityColor.occupancy
        case ..<75: GravityColor.strength
        default: GravityColor.negative
        }
    }

    static let bands: [RangeBand] = [
        RangeBand(from: 0, label: "0 %", name: "Wenig los", color: color(for: 0)),
        RangeBand(from: 25, label: "25 %", name: "Normal", color: color(for: 25)),
        RangeBand(from: 50, label: "50 %", name: "Gut besucht", color: color(for: 50)),
        RangeBand(from: 75, label: "75 %", name: "Voll", color: color(for: 75)),
    ]
}

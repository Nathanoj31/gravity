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
/// Auslastung ist eine Datenkategorie (`GravityColor.Data.occupancy`), keine Bewertung: Es gibt kein Grün oder Rot.
/// Die Balken unterscheiden die Zeit (vorbei, jetzt, erwartet), die Einordnung „Wenig los“ bis „Voll“
/// wird mit zunehmender Deckkraft desselben Violetts dargestellt.
enum OccupancyStyle {
    static let past = GravityColor.Data.occupancy.opacity(0.3)
    static let current = GravityColor.Data.occupancy
    static let expected = GravityColor.Data.occupancy.opacity(0.6)

    static func fill(for phase: OccupancyPhase) -> Color {
        switch phase {
        case .past: past
        case .current: current
        case .upcoming, .typical: expected
        }
    }

    /// Farbe einer Einordnung: je voller, desto kräftiger das Violett.
    static func color(for percentage: Int) -> Color {
        switch percentage {
        case ..<25: GravityColor.Data.occupancy.opacity(0.55)
        case ..<50: GravityColor.Data.occupancy.opacity(0.75)
        case ..<75: GravityColor.Data.occupancy.opacity(0.9)
        default: GravityColor.Data.occupancy
        }
    }

    static let bands: [RangeBand] = [
        RangeBand(from: 0, label: "0 %", name: "Wenig los", color: color(for: 0)),
        RangeBand(from: 25, label: "25 %", name: "Normal", color: color(for: 25)),
        RangeBand(from: 50, label: "50 %", name: "Gut besucht", color: color(for: 50)),
        RangeBand(from: 75, label: "75 %", name: "Voll", color: color(for: 75)),
    ]
}

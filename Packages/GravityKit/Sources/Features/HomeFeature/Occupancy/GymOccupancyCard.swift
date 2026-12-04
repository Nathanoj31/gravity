import DesignSystem
import GymOccupancyService
import SwiftUI

/// Kachel mit der aktuellen Auslastung und dem heutigen Verlauf (SY-05).
struct GymOccupancyCard: View {
    let model: GymOccupancyModel
    var now: Date = .now

    var body: some View {
        switch model.state {
        case .idle, .loading:
            GravityTile(title: "Gym-Auslastung", value: "…", subtitle: "Wird geladen", accent: GravityColor.occupancy)
        case .unavailable:
            GravityTile(title: "Gym-Auslastung", value: "–", subtitle: "Nicht verfügbar", accent: GravityColor.occupancy)
        case .loaded(let week):
            let today = week.slots(on: GymWeekday(date: now))
            let current = week.current
            GravityTile(
                title: "Gym-Auslastung",
                value: current.map { "\($0.percentage) %" } ?? "Geschlossen",
                subtitle: current?.levelText ?? "Gerade keine Daten",
                subtitleColor: current.map { OccupancyStyle.color(for: $0.percentage) },
                accent: GravityColor.occupancy
            ) {
                OccupancyBars(slots: today)
            }
        }
    }
}

/// Schlanke Stundenbalken für die Kachel: vergangen gedämpft, jetzt in der Akzentfarbe, Prognose umrandet.
/// Die Höhe richtet sich nach der vollsten Stunde, damit kein leerer Raum über den Balken bleibt.
struct OccupancyBars: View {
    let slots: [OccupancySlot]

    var body: some View {
        let peak = CGFloat(max(slots.map(\.percentage).max() ?? 0, 1))
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(slots) { slot in
                    OccupancyStyle.bar(for: slot)
                        .frame(height: max(2, proxy.size.height * CGFloat(slot.percentage) / peak))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Gemeinsame Farben der Auslastung für Kachel und Detailseite.
enum OccupancyStyle {
    static let past = GravityColor.occupancy.opacity(0.55)
    static let future = GravityColor.occupancy.opacity(0.22)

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

    @MainActor
    @ViewBuilder
    static func bar(for slot: OccupancySlot) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        if slot.isCurrent {
            shape.fill(GravityColor.accent)
        } else if slot.isFuture {
            shape.fill(future)
                .overlay(shape.strokeBorder(GravityColor.occupancy.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
        } else {
            shape.fill(past)
        }
    }
}

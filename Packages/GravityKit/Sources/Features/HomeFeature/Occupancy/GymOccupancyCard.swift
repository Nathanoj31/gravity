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
            GravityTile(title: "Gym-Auslastung", value: "…", subtitle: "Wird geladen", accent: GravityColor.cardio)
        case .unavailable:
            GravityTile(title: "Gym-Auslastung", value: "–", subtitle: "Nicht verfügbar", accent: GravityColor.cardio)
        case .loaded(let week):
            let today = week.slots(on: GymWeekday(date: now))
            let current = week.current
            GravityTile(
                title: "Gym-Auslastung",
                value: current.map { "\($0.percentage) %" } ?? "Geschlossen",
                subtitle: current?.levelText ?? "Gerade keine Daten",
                accent: GravityColor.cardio
            ) {
                OccupancyBars(slots: today, compact: true)
            }
        }
    }
}

/// Stündliche Balken: vergangen gedämpft, aktuell hervorgehoben, Prognose gestrichelt umrandet.
struct OccupancyBars: View {
    let slots: [OccupancySlot]
    var compact = false

    var body: some View {
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: compact ? 2 : 4) {
                ForEach(slots) { slot in
                    VStack(spacing: 4) {
                        bar(for: slot)
                            .frame(height: max(2, proxy.size.height * barShare * CGFloat(slot.percentage) / 100))
                        if !compact {
                            Text(slot.hour % 3 == 0 ? "\(slot.hour)" : " ")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(GravityColor.textTertiary)
                                .fixedSize()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .accessibilityElement()
                    .accessibilityLabel("\(slot.hour) Uhr")
                    .accessibilityValue("\(slot.percentage) Prozent\(slot.isCurrent ? ", jetzt" : "")")
                }
            }
        }
    }

    private var barShare: CGFloat { compact ? 1 : 0.85 }

    @ViewBuilder
    private func bar(for slot: OccupancySlot) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        if slot.isCurrent {
            shape.fill(GravityColor.accentDefault)
        } else if slot.isFuture {
            shape.fill(GravityColor.cardio.opacity(0.25))
                .overlay(shape.strokeBorder(GravityColor.cardio.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
        } else {
            shape.fill(GravityColor.cardio.opacity(0.6))
        }
    }
}

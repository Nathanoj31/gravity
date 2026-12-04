import DesignSystem
import GymOccupancyService
import SwiftUI

/// Schmale Zeile für den Kopf des Home-Tabs: Auslastung jetzt, Einordnung und heutiger Verlauf (SY-05).
struct GymOccupancyStrip: View {
    let model: GymOccupancyModel
    var now: Date = .now

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Image(systemName: "person.3.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GravityColor.occupancy)
                .frame(width: 34, height: 34)
                .background(GravityColor.occupancy.opacity(0.18), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Gym jetzt")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(valueText)
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                    if let current = model.week?.current {
                        Text(current.levelText)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(OccupancyStyle.color(for: current.percentage))
                    }
                }
            }
            Spacer(minLength: GravitySpacing.xSmall)
            if let week = model.week {
                OccupancyBars(slots: week.slots(on: GymWeekday(date: now)))
                    .frame(width: 96, height: 30)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GravityColor.textTertiary)
        }
        .padding(.horizontal, GravitySpacing.small)
        .padding(.vertical, GravitySpacing.xSmall)
        .background(GravityColor.surface.opacity(0.7), in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var valueText: String {
        switch model.state {
        case .idle, .loading: "…"
        case .unavailable: String(localized: "Nicht verfügbar")
        case .loaded(let week): week.current.map { "\($0.percentage) %" } ?? String(localized: "Geschlossen")
        }
    }
}

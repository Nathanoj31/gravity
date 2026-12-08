import DesignSystem
import GymOccupancyService
import SwiftUI

/// Schmale Zeile für den Kopf des Home-Tabs: Auslastung jetzt, Einordnung und heutiger Verlauf (SY-05).
/// Ist das Gym zu, zeigt sie statt der Balken, wann es wieder Werte gibt.
struct GymOccupancyStrip: View {
    let model: GymOccupancyModel
    var now: Date = .now

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Image(systemName: "person.3.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GravityColor.Data.occupancy)
                .frame(width: 34, height: 34)
                .background(GravityColor.Data.occupancy.opacity(0.18), in: .circle)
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
                        .skeleton(isLoading)
                    if let current = model.week?.current {
                        Text(current.levelText)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(OccupancyStyle.color(for: current.percentage))
                    } else if let reopening {
                        Text(reopening)
                            .font(.subheadline)
                            .foregroundStyle(GravityColor.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            Spacer(minLength: GravitySpacing.xSmall)
            if let week = model.week, week.current != nil {
                OccupancyBars(week: week, day: GymWeekday(date: now), now: now)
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

    /// Wann es wieder Werte gibt, z. B. „ab 9 Uhr“ oder „Mo ab 9 Uhr“.
    private var reopening: String? {
        guard let week = model.week else { return nil }
        switch week.todayStatus(now: now) {
        case .open: return nil
        case .opensLater(let hour): return String(localized: "ab \(hour) Uhr")
        case .closedForToday(let day?, let hour?):
            return day == GymWeekday(date: now).next
                ? String(localized: "morgen ab \(hour) Uhr")
                : String(localized: "\(day.shortName) ab \(hour) Uhr")
        case .closedForToday: return nil
        }
    }

    /// Solange die Werte laden, steht ein schimmernder Platzhalter statt „…“.
    private var isLoading: Bool {
        switch model.state {
        case .idle, .loading: true
        default: false
        }
    }

    private var valueText: String {
        switch model.state {
        case .idle, .loading: "00 %"
        case .unavailable: String(localized: "Nicht verfügbar")
        case .loaded(let week): week.current.map { "\($0.percentage) %" } ?? String(localized: "Geschlossen")
        }
    }
}

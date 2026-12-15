import DesignSystem
import GymOccupancyService
import SwiftUI

/// Karte für den Kopf des Home-Tabs: Auslastung jetzt mit Einordnung, kurzer Ausblick und der Tagesverlauf
/// über die volle Breite (SY-05, Jonathans Wahl „Karte mit Tagesverlauf“).
///
/// Ist das Gym zu, stehen keine Balken da, nur wann es wieder Werte gibt.
struct GymOccupancyCard: View {
    let model: GymOccupancyModel
    var now: Date = .now

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(spacing: GravitySpacing.xSmall) {
                Image(systemName: "person.3.fill")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.Data.occupancy)
                    .accessibilityHidden(true)
                Text("Gym jetzt")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right")
                    .font(.gravity(.subheadline, weight: .medium))
                    .foregroundStyle(GravityColor.textTertiary)
                    .accessibilityHidden(true)
            }
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                Text(valueText)
                    .font(.gravity(.title2, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
                    .skeleton(isLoading)
                if let current = model.week?.current {
                    Text(current.levelText)
                        .font(.gravity(.headline))
                        .foregroundStyle(OccupancyStyle.color(for: current.percentage))
                }
                Spacer(minLength: GravitySpacing.xSmall)
                if let note = trailingNote {
                    Text(note)
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            if let line = model.openingLine(now: now) {
                Text(line.text)
                    .font(.gravity(.footnote, weight: line.isSpecial ? .semibold : .regular))
                    .foregroundStyle(line.isSpecial ? GravityColor.Status.warning : GravityColor.textSecondary)
            }
            if let week = model.week, week.current != nil {
                let day = GymWeekday(date: now)
                OccupancyBars(week: week, day: day, now: now)
                    .frame(height: 46)
                    .padding(.top, GravitySpacing.xxSmall)
                hourAxis(week.slots(on: day))
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// Erste, mittlere und letzte Stunde unter den Balken.
    @ViewBuilder
    private func hourAxis(_ slots: [OccupancySlot]) -> some View {
        if let first = slots.first, let last = slots.last, slots.count > 2 {
            HStack {
                Text(verbatim: "\(first.hour)")
                Spacer()
                Text(verbatim: "\(slots[slots.count / 2].hour)")
                Spacer()
                Text(verbatim: "\(last.hour)")
            }
            .font(.gravity(.caption2, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(GravityColor.textTertiary)
            .accessibilityHidden(true)
        }
    }

    /// Rechts neben dem Wert: Ausblick bei offenem Gym, sonst wann es wieder Werte gibt.
    private var trailingNote: String? {
        guard let week = model.week else { return nil }
        if let current = week.current {
            return outlook(week: week, current: current)
        }
        return reopening
    }

    /// „Am vollsten um 18 Uhr“, wenn es später deutlich voller wird, „Wird ruhiger“, wenn es abnimmt.
    private func outlook(week: GymWeekOccupancy, current: OccupancySlot) -> String? {
        let later = week.slots(on: GymWeekday(date: now)).filter { $0.hour > current.hour }
        guard let peak = later.max(by: { $0.percentage < $1.percentage }) else { return nil }
        if peak.percentage >= current.percentage + 10 {
            return String(localized: "Am vollsten um \(peak.hour) Uhr")
        }
        if peak.percentage <= current.percentage - 10 {
            return String(localized: "Wird ruhiger")
        }
        return nil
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

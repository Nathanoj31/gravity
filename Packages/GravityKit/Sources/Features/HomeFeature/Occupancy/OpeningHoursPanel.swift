import DesignSystem
import GymOccupancyService
import SwiftUI

/// Öffnungszeiten von der Clubseite in der Auslastungs-Detailseite (Ideenliste 15.12.2026, Variante 1A):
/// Wochentage zusammengefasst, darunter die kommenden Sondertage. Früherer Schluss steht orange.
struct OpeningHoursPanel: View {
    let hours: GymOpeningHours
    var now: Date = .now

    var body: some View {
        let special = hours.upcomingSpecial(from: now)
        GravityPanel("Öffnungszeiten", footer: "Laut Clubseite · Stand \(hours.fetchedAt.formatted(date: .abbreviated, time: .shortened))") {
            ForEach(Array(hours.weeklySummary.enumerated()), id: \.offset) { _, group in
                PanelRow(group.days, value: group.hours.text)
            }
            ForEach(special.prefix(8)) { day in
                let isEarly = day.date().map { hours.closesEarly(on: $0) != nil } ?? false
                PanelRow(
                    label(for: day),
                    value: day.hours.text,
                    systemImage: isEarly ? "clock.badge.exclamationmark" : nil,
                    color: GravityColor.Status.warning,
                    detail: isEarly ? String(localized: "Früher zu als sonst") : nil
                )
            }
        }
    }

    /// „Do 24.12.“
    private func label(for day: SpecialHours) -> String {
        guard let date = day.date() else { return "\(day.day).\(day.month)." }
        return "\(GymWeekday(date: date).shortName) \(day.day).\(day.month)."
    }
}

import DesignSystem
import GymOccupancyService
import SwiftUI

/// Auslastung je Wochentag und Stunde: vergangen, jetzt und voraussichtlich (SY-05).
struct GymOccupancyView: View {
    let model: GymOccupancyModel
    @State private var day = GymWeekday(date: .now)

    var body: some View {
        GravityScreen("Gym-Auslastung") {
            Picker("Wochentag", selection: $day) {
                ForEach(GymWeekday.allCases) { Text($0.shortName).tag($0) }
            }
            .pickerStyle(.segmented)

            switch model.state {
            case .idle, .loading:
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            case .unavailable(let message):
                ContentUnavailableView("Nicht verfügbar", systemImage: "wifi.exclamationmark", description: Text(message))
            case .loaded(let week):
                content(week)
            }
        }
        .refreshable { await model.load(forceRefresh: true) }
        .task { await model.load() }
    }

    @ViewBuilder
    private func content(_ week: GymWeekOccupancy) -> some View {
        let slots = week.slots(on: day)
        if let current = week.current, day == GymWeekday(date: .now) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(current.percentage) %")
                    .font(GravityFont.tileValue)
                    .monospacedDigit()
                Text("jetzt · \(current.levelText)")
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        if slots.isEmpty {
            ContentUnavailableView(
                "Keine Daten",
                systemImage: "calendar.badge.exclamationmark",
                description: Text("Für diesen Tag liefert die Website keine Werte.")
            )
        } else {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                OccupancyBars(slots: slots)
                    .frame(height: 180)
                legend
                if let quiet = quietestUpcoming(in: slots) {
                    Label("Am ruhigsten: \(quiet.hour):00 Uhr (\(quiet.percentage) %)", systemImage: "leaf")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            .padding(GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        }
        Text("Stand \(week.fetchedAt.formatted(date: .omitted, time: .shortened)) · Quelle: Website des Gyms")
            .font(.caption)
            .foregroundStyle(GravityColor.textTertiary)
    }

    private var legend: some View {
        HStack(spacing: GravitySpacing.medium) {
            legendItem("Vergangen", color: GravityColor.cardio.opacity(0.6))
            legendItem("Jetzt", color: GravityColor.accentDefault)
            legendItem("Erwartet", color: GravityColor.cardio.opacity(0.25))
        }
        .font(.caption2)
        .foregroundStyle(GravityColor.textSecondary)
    }

    private func legendItem(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            Text(title)
        }
    }

    /// Ruhigste Stunde ab jetzt bzw. des ganzen Tages, wenn keine Prognose markiert ist.
    private func quietestUpcoming(in slots: [OccupancySlot]) -> OccupancySlot? {
        let upcoming = slots.filter { $0.isFuture || $0.isCurrent }
        return (upcoming.isEmpty ? slots : upcoming).min { $0.percentage < $1.percentage }
    }
}

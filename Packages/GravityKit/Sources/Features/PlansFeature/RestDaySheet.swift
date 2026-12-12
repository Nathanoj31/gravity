import DesignSystem
import Domain
import SwiftUI

/// Kleines Blatt nach einem Tipp auf einen Tag ohne Training (Variante 5A, 09.12.2026):
/// Tag als Ruhetag planen bzw. freigeben oder eine längere Pause bis zu einem Datum eintragen.
/// Geplante Ruhetage brechen die Serie nicht (`PlannedRestDays`).
struct RestDaySheet: View {
    let day: DayPillStrip.Day

    @Environment(\.dismiss) private var dismiss
    @AppStorage(PlannedRestDays.storageKey) private var restDaysStorage = ""
    @State private var isPickingEnd = false
    @State private var endDate: Date

    private let calendar = Calendar(identifier: .gregorian)

    init(day: DayPillStrip.Day) {
        self.day = day
        _endDate = State(initialValue: Calendar(identifier: .gregorian).date(byAdding: .day, value: 6, to: day.id) ?? day.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(day.id.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(GravityFormat.locale)))
                    .font(.gravity(.title3, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(statusText)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            if isPickingEnd {
                DatePicker("Pause bis", selection: $endDate, in: day.id..., displayedComponents: .date)
                    .font(.gravity(.body, weight: .medium))
                    .foregroundStyle(GravityColor.textPrimary)
                PrimaryActionButton(pauseTitle, systemImage: "moon.fill", action: planPause)
            } else {
                HStack(spacing: GravitySpacing.xSmall) {
                    SecondaryActionButton(day.isRestDay ? "Ruhetag entfernen" : "Ruhetag", action: toggleDay)
                    SecondaryActionButton("Pause bis …") {
                        withAnimation(.snappy) { isPickingEnd = true }
                    }
                }
            }
        }
        .padding(GravitySpacing.medium)
        .padding(.top, GravitySpacing.xSmall)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .presentationDetents([isPickingEnd ? .height(260) : .height(170)])
        .presentationDragIndicator(.visible)
        .gravitySheet()
    }

    private var statusText: String {
        if day.isRestDay { return String(localized: "Als Ruhetag geplant · Serie läuft weiter") }
        return day.isFuture || day.isToday
            ? String(localized: "Noch kein Training geplant")
            : String(localized: "Kein Training")
    }

    private var pauseDays: Int {
        (calendar.dateComponents([.day], from: calendar.startOfDay(for: day.id), to: calendar.startOfDay(for: endDate)).day ?? 0) + 1
    }

    private var pauseTitle: String {
        String(localized: "\(GravityFormat.count(pauseDays, "Ruhetag", "Ruhetage")) planen")
    }

    private func toggleDay() {
        var restDays = PlannedRestDays(storage: restDaysStorage)
        restDays.set(!day.isRestDay, on: day.id, calendar: calendar)
        withAnimation(.snappy) { restDaysStorage = restDays.storage }
        dismiss()
    }

    /// Trägt jeden Tag von `day` bis einschließlich `endDate` als Ruhetag ein.
    private func planPause() {
        var restDays = PlannedRestDays(storage: restDaysStorage)
        var date = calendar.startOfDay(for: day.id)
        let end = calendar.startOfDay(for: endDate)
        while date <= end {
            restDays.set(true, on: date, calendar: calendar)
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        withAnimation(.snappy) { restDaysStorage = restDays.storage }
        dismiss()
    }
}

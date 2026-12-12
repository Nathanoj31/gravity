import SwiftUI

/// Woche als Reihe von Tageskreisen (Variante „Datum im Kreis“, 09.12.2026): Wochentag oben, darunter das Datum im Kreis.
///
/// - Trainierte Tage: Kreis in der Datenfarbe gefüllt; bei mehreren Trainings ein zusätzlicher Ring außen.
/// - Geplante Ruhetage: gestrichelter Kreis mit Mond statt Datum.
/// - Heute: weißer Ring, nie rot.
/// - Vergangene Tage ohne Training: graue Fläche; kommende Tage: nur das Datum, blass.
/// Ein Tipp auf einen Tag ohne Training ruft `onSelectDay` auf (z. B. Ruhetag planen).
public struct DayPillStrip: View {
    /// Ein Tag in der Leiste.
    public struct Day: Identifiable, Hashable, Sendable {
        public let id: Date
        public let weekday: String
        public let dayOfMonth: Int
        /// Anzahl Trainings an diesem Tag; 0 heißt Ruhetag.
        public let workouts: Int
        public let isToday: Bool
        public let isFuture: Bool
        /// Bewusst geplanter Ruhetag (Urlaub, krank); bricht die Serie nicht.
        public let isRestDay: Bool
        /// Zuhause- oder GtG-Einheit an diesem Tag; ohne Gym-Training als violetter Ring (Variante 5C).
        public let hasHomeActivity: Bool

        public init(
            date: Date,
            weekday: String,
            dayOfMonth: Int,
            workouts: Int,
            isToday: Bool,
            isFuture: Bool,
            isRestDay: Bool = false,
            hasHomeActivity: Bool = false
        ) {
            id = date
            self.weekday = weekday
            self.dayOfMonth = dayOfMonth
            self.workouts = workouts
            self.isToday = isToday
            self.isFuture = isFuture
            self.isRestDay = isRestDay
            self.hasHomeActivity = hasHomeActivity
        }
    }

    private let days: [Day]
    private let color: Color
    private let onSelectDay: (@MainActor (Day) -> Void)?

    public init(
        days: [Day],
        color: Color = GravityColor.Data.strength,
        onSelectDay: (@MainActor (Day) -> Void)? = nil
    ) {
        self.days = days
        self.color = color
        self.onSelectDay = onSelectDay
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                if let onSelectDay, day.workouts == 0, !day.hasHomeActivity {
                    Button {
                        onSelectDay(day)
                    } label: {
                        cell(day)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Ruhetag planen; geplante Ruhetage brechen die Serie nicht")
                } else {
                    cell(day)
                }
            }
        }
    }

    private func cell(_ day: Day) -> some View {
        VStack(spacing: 6) {
            Text(day.weekday)
                .font(.gravity(.caption, weight: .semibold))
                .foregroundStyle(day.isToday ? GravityColor.textPrimary : GravityColor.textTertiary)
            circle(day)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.isToday ? String(localized: "Heute, \(day.weekday) \(day.dayOfMonth)") : "\(day.weekday) \(day.dayOfMonth)")
        .accessibilityValue(accessibilityValue(day))
    }

    private static let size: CGFloat = 40

    private func circle(_ day: Day) -> some View {
        ZStack {
            if day.workouts > 0 {
                Circle().fill(color)
            } else if day.hasHomeActivity {
                Circle().strokeBorder(GravityColor.Data.home, lineWidth: 2.5)
            } else if day.isRestDay {
                Circle().strokeBorder(GravityColor.textTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            } else if !day.isFuture {
                Circle().fill(GravityColor.surface)
            }
            if day.isToday {
                Circle().strokeBorder(GravityColor.textPrimary, lineWidth: 2)
                    .padding(day.hasHomeActivity && day.workouts == 0 ? 4 : 0)
            }
            if day.isRestDay && day.workouts == 0 && !day.hasHomeActivity {
                Image(systemName: "moon.fill")
                    .font(.gravity(.footnote, weight: .bold))
                    .foregroundStyle(GravityColor.textSecondary)
            } else {
                Text("\(day.dayOfMonth)")
                    .font(.gravity(.headline))
                    .monospacedDigit()
                    .foregroundStyle(dateColor(day))
            }
        }
        .frame(width: Self.size, height: Self.size)
        .padding(3)
        .overlay {
            if day.workouts > 1 {
                Circle().strokeBorder(color, lineWidth: 1.5)
            }
        }
    }

    private func dateColor(_ day: Day) -> Color {
        if day.workouts > 0 { return GravityColor.background }
        if day.isFuture && !day.isToday { return GravityColor.textTertiary }
        return GravityColor.textPrimary
    }

    private func accessibilityValue(_ day: Day) -> String {
        switch day.workouts {
        case 0 where day.hasHomeActivity: String(localized: "Zuhause trainiert")
        case 0 where day.isRestDay: String(localized: "Ruhetag")
        case 0 where day.isFuture: String(localized: "Noch offen")
        case 0: String(localized: "Kein Training")
        case 1: String(localized: "1 Training")
        default: String(localized: "\(day.workouts) Trainings")
        }
    }
}
#Preview {
    let start = Calendar.current.startOfDay(for: .now)
    DayPillStrip(days: (0..<7).map { offset in
        DayPillStrip.Day(
            date: start.addingTimeInterval(Double(offset) * 86_400),
            weekday: ["M", "D", "M", "D", "F", "S", "S"][offset],
            dayOfMonth: offset + 1,
            workouts: [0, 1, 0, 2, 0, 0, 0][offset],
            isToday: offset == 3,
            isFuture: offset > 3
        )
    })
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

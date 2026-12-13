import SwiftUI

/// Woche als Reihe von Tagesspalten (Design-Runde 4, 9B „Datum + Plan-Kürzel“): Wochentag, Datum und darunter,
/// was an dem Tag trainiert wurde oder geplant ist.
///
/// - Trainierte Tage: Kürzel (z. B. „Push“) in der Datenfarbe, bei mehreren Trainings „2×“.
/// - Zuhause-Einheiten: „Zuhause“ in Violett. Geplante Ruhetage: Mond.
/// - Geplant (nächster Plan-Tag): Kürzel blass. Sonst ein Strich.
/// - Heute: weiße Kontur um die ganze Spalte, nie rot.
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
        /// Zuhause- oder GtG-Einheit an diesem Tag; ohne Gym-Training violett beschriftet.
        public let hasHomeActivity: Bool
        /// Kurzer Name unter dem Datum: trainierter oder geplanter Plan-Tag, z. B. „Push“.
        public let label: String?

        public init(
            date: Date,
            weekday: String,
            dayOfMonth: Int,
            workouts: Int,
            isToday: Bool,
            isFuture: Bool,
            isRestDay: Bool = false,
            hasHomeActivity: Bool = false,
            label: String? = nil
        ) {
            id = date
            self.weekday = weekday
            self.dayOfMonth = dayOfMonth
            self.workouts = workouts
            self.isToday = isToday
            self.isFuture = isFuture
            self.isRestDay = isRestDay
            self.hasHomeActivity = hasHomeActivity
            self.label = label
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
        VStack(spacing: 3) {
            Text(day.weekday)
                .font(.gravity(.caption2, weight: .semibold))
                .foregroundStyle(day.isToday ? GravityColor.textPrimary : GravityColor.textTertiary)
            Text("\(day.dayOfMonth)")
                .font(.gravity(.headline, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(day.isFuture && !day.isToday ? GravityColor.textSecondary : GravityColor.textPrimary)
            caption(day)
                .frame(height: 14)
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity)
        .overlay {
            if day.isToday {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(GravityColor.textPrimary, lineWidth: 1.5)
            }
        }
        .padding(.horizontal, 2)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.isToday ? String(localized: "Heute, \(day.weekday) \(day.dayOfMonth)") : "\(day.weekday) \(day.dayOfMonth)")
        .accessibilityValue(accessibilityValue(day))
    }

    @ViewBuilder
    private func caption(_ day: Day) -> some View {
        if day.workouts > 1 {
            captionText("\(day.workouts)×", color: color)
        } else if day.workouts == 1 {
            captionText(day.label ?? String(localized: "Gym"), color: color)
        } else if day.hasHomeActivity {
            captionText(String(localized: "Zuhause"), color: GravityColor.Data.home)
        } else if day.isRestDay {
            Image(systemName: "moon.fill")
                .font(.gravity(.caption2, weight: .bold))
                .foregroundStyle(GravityColor.textSecondary)
        } else if let label = day.label {
            captionText(label, color: GravityColor.textSecondary)
        } else {
            captionText("–", color: GravityColor.textTertiary.opacity(0.6))
        }
    }

    private func captionText(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.gravity(size: 10, weight: .bold))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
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

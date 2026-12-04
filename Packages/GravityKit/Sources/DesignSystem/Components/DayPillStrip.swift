import SwiftUI

/// Woche als Reihe senkrechter Pillen wie bei Bevel: Wochentag, Datum und darunter ein Kreis
/// mit Symbol für trainierte Tage bzw. „Zz“ für Ruhetage. Heute ist mit einem Pfeil markiert.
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

        public init(date: Date, weekday: String, dayOfMonth: Int, workouts: Int, isToday: Bool, isFuture: Bool) {
            id = date
            self.weekday = weekday
            self.dayOfMonth = dayOfMonth
            self.workouts = workouts
            self.isToday = isToday
            self.isFuture = isFuture
        }
    }

    private let days: [Day]
    private let systemImage: String
    private let color: Color

    /// - Parameters:
    ///   - systemImage: Symbol für trainierte Tage, z. B. eine Hantel.
    ///   - color: Farbe trainierter Tage.
    public init(days: [Day], systemImage: String = "dumbbell.fill", color: Color = GravityColor.strength) {
        self.days = days
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            ForEach(days) { day in
                pill(day)
            }
        }
    }

    private func pill(_ day: Day) -> some View {
        VStack(spacing: GravitySpacing.xxSmall) {
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 9))
                .foregroundStyle(day.isToday ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(Color.clear))
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(day.weekday)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GravityColor.textTertiary)
                Text("\(day.dayOfMonth)")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(day.isToday ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.textPrimary))
                marker(day)
            }
            .padding(.top, GravitySpacing.xSmall)
            .padding(.bottom, 5)
            .frame(maxWidth: .infinity)
            .panelSurface(cornerRadius: 40, fill: GravityColor.surfaceElevated.opacity(day.isFuture ? 0.45 : 0.8))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.weekday) \(day.dayOfMonth)")
        .accessibilityValue(day.workouts > 0 ? String(localized: "\(day.workouts) Training") : String(localized: "Ruhetag"))
    }

    @ViewBuilder
    private func marker(_ day: Day) -> some View {
        ZStack(alignment: .topTrailing) {
            if day.workouts > 0 {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(color)
                    .frame(width: 34, height: 34)
                    .background(color.opacity(0.22), in: .circle)
                if day.workouts > 1 {
                    Text("\(day.workouts)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .frame(width: 16, height: 16)
                        .background(color, in: .circle)
                        .offset(x: 4, y: -4)
                }
            } else {
                Text("Zz")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(GravityColor.textTertiary)
                    .frame(width: 34, height: 34)
                    .overlay {
                        Circle().strokeBorder(
                            GravityColor.hairline,
                            style: StrokeStyle(lineWidth: 1.5, dash: day.isFuture ? [3, 3] : [])
                        )
                    }
            }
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

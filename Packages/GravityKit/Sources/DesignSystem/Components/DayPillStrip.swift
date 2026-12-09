import SwiftUI

/// Woche als Reihe senkrechter Pillen: Wochentag, Datum und darunter ein Kreis für den Tag.
///
/// - Trainierte Tage: gefüllter Kreis mit Symbol; bei mehreren Trainings steht statt des Symbols
///   die Anzahl („2×“), damit die Zahl ohne Legende lesbar ist.
/// - Vergangene Ruhetage: nur ein kleiner Punkt, damit nichts nach Schlaf-Tracking aussieht.
/// - Kommende Tage: gestrichelter Kreis.
/// - Geplante Ruhetage: Mond-Symbol. Ein Tipp auf einen Tag ohne Training plant bzw. entfernt ihn (`onToggleRestDay`).
/// - Heute: die ganze Pille ist in der Akzentfarbe umrandet.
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

        public init(
            date: Date,
            weekday: String,
            dayOfMonth: Int,
            workouts: Int,
            isToday: Bool,
            isFuture: Bool,
            isRestDay: Bool = false
        ) {
            id = date
            self.weekday = weekday
            self.dayOfMonth = dayOfMonth
            self.workouts = workouts
            self.isToday = isToday
            self.isFuture = isFuture
            self.isRestDay = isRestDay
        }
    }

    private let days: [Day]
    private let systemImage: String
    private let color: Color
    private let onToggleRestDay: (@MainActor (Day) -> Void)?

    /// - Parameters:
    ///   - systemImage: Symbol für trainierte Tage, z. B. eine Hantel.
    ///   - color: Farbe trainierter Tage.
    ///   - onToggleRestDay: Tipp auf einen Tag ohne Training plant bzw. entfernt einen Ruhetag; ohne Angabe nur Anzeige.
    public init(
        days: [Day],
        systemImage: String = "dumbbell.fill",
        color: Color = GravityColor.Data.strength,
        onToggleRestDay: (@MainActor (Day) -> Void)? = nil
    ) {
        self.days = days
        self.systemImage = systemImage
        self.color = color
        self.onToggleRestDay = onToggleRestDay
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            ForEach(days) { day in
                if let onToggleRestDay, day.workouts == 0 {
                    Menu {
                        Button(
                            day.isRestDay ? "Ruhetag entfernen" : "Als Ruhetag planen",
                            systemImage: day.isRestDay ? "xmark" : "moon.zzz"
                        ) {
                            onToggleRestDay(day)
                        }
                    } label: {
                        pill(day)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Geplante Ruhetage brechen die Serie nicht")
                } else {
                    pill(day)
                }
            }
        }
    }

    private func pill(_ day: Day) -> some View {
        VStack(spacing: 6) {
            Text(day.weekday)
                .font(.caption.weight(.semibold))
                .foregroundStyle(day.isToday ? GravityColor.textPrimary : GravityColor.textTertiary)
            Text("\(day.dayOfMonth)")
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
            marker(day)
        }
        .padding(.top, GravitySpacing.xSmall)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity)
        .panelSurface(cornerRadius: 40, fill: GravityColor.surfaceElevated.opacity(day.isFuture ? 0.45 : 0.8))
        .overlay {
            if day.isToday {
                Capsule().strokeBorder(GravityColor.textPrimary.opacity(0.85), lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.isToday ? String(localized: "Heute, \(day.weekday) \(day.dayOfMonth)") : "\(day.weekday) \(day.dayOfMonth)")
        .accessibilityValue(accessibilityValue(day))
    }

    private func marker(_ day: Day) -> some View {
        Group {
            if day.workouts > 1 {
                Text("\(day.workouts)×")
                    .font(.footnote.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(color)
            } else if day.workouts == 1 {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(color)
            } else if day.isRestDay {
                Image(systemName: "moon.zzz.fill")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(GravityColor.textSecondary)
            } else if day.isFuture || day.isToday {
                Circle()
                    .strokeBorder(GravityColor.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            } else {
                Circle()
                    .fill(GravityColor.textTertiary)
                    .frame(width: 5, height: 5)
            }
        }
        .frame(width: 34, height: 34)
        .background {
            if day.workouts > 0 {
                Circle().fill(color.opacity(0.22))
            }
        }
    }

    private func accessibilityValue(_ day: Day) -> String {
        switch day.workouts {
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

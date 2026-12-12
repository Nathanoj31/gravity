import SwiftUI

/// Montag bis Sonntag als schmale Balken unter dem Wochenkopf auf Home (Variante „Kompakt mit Balken“).
///
/// Trainierte Tage in der Datenfarbe, heute mit weißem Rand, geplante Ruhetage gestrichelt.
/// Gleiche Tagesdaten wie `WeekDots`, damit beide Darstellungen austauschbar bleiben.
public struct WeekBars: View {
    private let days: [WeekDots.Day]
    private let color: Color

    public init(days: [WeekDots.Day], color: Color = GravityColor.Data.strength) {
        self.days = days
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 5) {
            ForEach(days) { day in
                VStack(spacing: 6) {
                    bar(for: day)
                        .frame(height: 10)
                    Text(day.label)
                        .font(.gravity(.caption, weight: day.isToday ? .bold : .medium))
                        .foregroundStyle(day.isToday ? GravityColor.textPrimary : GravityColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.label)
                .accessibilityValue(day.isDone ? "trainiert" : (day.isRestDay ? "Ruhetag" : "kein Training"))
            }
        }
    }

    @ViewBuilder
    private func bar(for day: WeekDots.Day) -> some View {
        let shape = Capsule()
        ZStack {
            if day.isDone {
                shape.fill(color)
            } else if day.isRestDay {
                shape.strokeBorder(GravityColor.textTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            } else {
                shape.fill(GravityColor.surface)
            }
        }
        .overlay {
            if day.isToday {
                shape.strokeBorder(GravityColor.textPrimary.opacity(0.8), lineWidth: 2)
            }
        }
    }
}

#Preview {
    WeekBars(days: [
        .init(label: "Mo", isDone: true, isToday: false),
        .init(label: "Di", isDone: false, isToday: false),
        .init(label: "Mi", isDone: true, isToday: false),
        .init(label: "Do", isDone: false, isToday: true),
        .init(label: "Fr", isDone: false, isToday: false),
        .init(label: "Sa", isDone: false, isToday: false, isRestDay: true),
        .init(label: "So", isDone: false, isToday: false),
    ])
    .padding()
    .background(GravityColor.background)
}

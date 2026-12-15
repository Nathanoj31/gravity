import Domain
import SwiftUI

public extension ReminderKind {
    /// Farbe der Erinnerung in Einstellungen, Tagesleiste und Symbolen.
    /// Datenfarben nach Bereich: Skill blau, Kraft/GtG orange, Gewohnheiten türkis/violett, Ernährung grün.
    var tint: Color {
        switch self {
        case .handstand: GravityColor.Data.body
        case .gtg, .saturdaySession: GravityColor.Data.strength
        case .creatine: GravityColor.Data.cardio
        case .phoneAway: GravityColor.Data.occupancy
        case .maxTest: GravityColor.Data.records
        case .protein: GravityColor.Status.success
        case .gymHours: GravityColor.Status.warning
        }
    }
}

/// Wochentage im Kreis zum An- und Abwählen (Erinnerung einstellen, Variante 2B).
/// Reihenfolge Montag bis Sonntag; gespeichert wird wie `Calendar` (1 = Sonntag … 7 = Samstag).
public struct WeekdayCircles: View {
    @Binding private var selection: Set<Int>

    public init(selection: Binding<Set<Int>>) {
        _selection = selection
    }

    private static let order = [2, 3, 4, 5, 6, 7, 1]

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(Self.order, id: \.self) { weekday in
                let isOn = selection.contains(weekday)
                Button {
                    toggle(weekday)
                } label: {
                    Text(Self.letter(weekday))
                        .font(.gravity(.subheadline, weight: .bold))
                        .foregroundStyle(isOn ? GravityColor.background : GravityColor.textTertiary)
                        .frame(width: 38, height: 38)
                        .selectableOutlineBackground(isOn, in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text(Self.name(weekday)))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .gravityHaptic(.selection, trigger: selection)
    }

    /// Mindestens ein Tag bleibt an.
    private func toggle(_ weekday: Int) {
        if selection.contains(weekday) {
            guard selection.count > 1 else { return }
            selection.remove(weekday)
        } else {
            selection.insert(weekday)
        }
    }

    private static func letter(_ weekday: Int) -> String {
        String(name(weekday).prefix(1))
    }

    private static func name(_ weekday: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        return calendar.weekdaySymbols[weekday - 1]
    }
}

import SwiftUI

/// Sieben Wochentag-Kapseln Mo–So zum An- und Abwählen, z. B. feste Tage eines Plan-Tags (Variante 1B, 14.12.2026).
/// Gewählte Tage mit Rand und Schrift in der Akzentfarbe, übrige leise. Zählung wie `Calendar` (1 = Sonntag … 7 = Samstag).
public struct WeekdayChipRow: View {
    private let selection: Set<Int>
    private let onToggle: (Int) -> Void

    public init(selection: Set<Int>, onToggle: @escaping (Int) -> Void) {
        self.selection = selection
        self.onToggle = onToggle
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.xxSmall) {
            ForEach(GravityFormat.mondayFirstWeekdays, id: \.self) { weekday in
                let isOn = selection.contains(weekday)
                Button {
                    onToggle(weekday)
                } label: {
                    Text(GravityFormat.weekdayShort(weekday))
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(isOn ? GravityColor.accent : GravityColor.textTertiary)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .overlay(
                            Capsule().strokeBorder(isOn ? GravityColor.accent : GravityColor.outline.opacity(0.5), lineWidth: 1.5)
                        )
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(GravityFormat.weekdayName(weekday)))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .gravityHaptic(.selection, trigger: selection)
    }
}

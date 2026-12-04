import DesignSystem
import SwiftUI

/// Einheiten und Akzentfarbe (SE-01, SE-02).
struct PreferencesSection: View {
    @AppStorage(GravityUnits.weightKey) private var weightUnit = WeightUnit.kilograms
    @AppStorage(GravityUnits.distanceKey) private var distanceUnit = DistanceUnit.kilometers
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.red

    var body: some View {
        SettingsGroup(
            "Darstellung",
            footer: "Gespeichert wird immer in kg und km. Die Umrechnung betrifft nur Anzeige und Eingabe."
        ) {
            SettingsRow("Gewicht", systemImage: "scalemass.fill", tint: GravityColor.strength) {
                Picker("Gewicht", selection: $weightUnit) {
                    ForEach(WeightUnit.allCases) { Text($0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            SettingsRow("Distanz", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", tint: GravityColor.cardio) {
                Picker("Distanz", selection: $distanceUnit) {
                    ForEach(DistanceUnit.allCases) { Text($0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            accentRow
        }
    }

    /// Farbwahl direkt in der Zeile statt auf einer Unterseite.
    private var accentRow: some View {
        VStack(spacing: 0) {
            SettingsRow("Akzentfarbe", systemImage: "paintpalette.fill", tint: accent.color) {
                Text(accent.name)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            HStack(spacing: 0) {
                ForEach(AccentChoice.allCases) { choice in
                    Button {
                        accent = choice
                    } label: {
                        Circle()
                            .fill(choice.color)
                            .frame(width: 28, height: 28)
                            .padding(3)
                            .overlay {
                                Circle().strokeBorder(.white, lineWidth: accent == choice ? 2.5 : 0)
                            }
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(choice.name))
                    .accessibilityAddTraits(accent == choice ? .isSelected : [])
                }
            }
            .padding(.horizontal, SettingsMetrics.rowHorizontal)
            .padding(.bottom, GravitySpacing.medium)
            .gravityHaptic(.selection, trigger: accent)
        }
    }
}

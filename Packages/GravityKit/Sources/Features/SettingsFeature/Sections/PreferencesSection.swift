import DesignSystem
import SwiftUI

/// Einheiten und Akzentfarbe (SE-01, SE-02).
struct PreferencesSection: View {
    @AppStorage(GravityUnits.weightKey) private var weightUnit = WeightUnit.kilograms
    @AppStorage(GravityUnits.distanceKey) private var distanceUnit = DistanceUnit.kilometers
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.red
    @AppStorage(ScreenBackdrop.starFieldSettingKey) private var showsStarField = true
    @AppStorage(SurfaceStyle.storageKey) private var surfaceStyle = SurfaceStyle.boxes
    @AppStorage(FontChoice.storageKey) private var fontChoice = FontChoice.system

    var body: some View {
        // Vorschau, Farbkreise, darunter Look und Einheiten (Variante 15A vom 09.12.2026).
        accentPreview
        GravityPanel {
            accentRow
        }
        GravityPanel(
            footer: "Sternenhimmel an: Übersichten wie Home und Übungen liegen auf dem Sternenhimmel der Skills. Aus: grauer Kopf wie vorher. "
                + "Flächen: Boxen wie bisher oder ein Raster ohne Boxen (A Linien, B nur Abstand, C Eckmarken). Schrift: SF Pro oder Space Grotesk."
        ) {
            PanelToggleRow(
                title: String(localized: "Sternenhimmel"),
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                isOn: $showsStarField.animation()
            )
            PanelPickerRow(
                title: String(localized: "Flächen"),
                systemImage: "square.grid.2x2",
                tint: GravityColor.body,
                selection: $surfaceStyle.animation()
            ) {
                ForEach(SurfaceStyle.allCases) { Text($0.title).tag($0) }
            }
            PanelPickerRow(
                title: String(localized: "Schrift"),
                systemImage: "textformat",
                tint: GravityColor.cardio,
                selection: $fontChoice
            ) {
                ForEach(FontChoice.allCases) { Text($0.title).tag($0) }
            }
            if fontChoice == .spaceGrotesk {
                // Sofort sichtbar, ob die Schrift wirklich geladen ist.
                Text(GravityFontRegistry.isSpaceGroteskAvailable ? "Gravity · 12.450 kg · Bankdrücken" : "Space Grotesk konnte nicht geladen werden.")
                    .font(.gravity(.title3, weight: .semibold))
                    .foregroundStyle(GravityFontRegistry.isSpaceGroteskAvailable ? GravityColor.textPrimary : GravityColor.Status.alert)
            }
            PanelLinkRow(
                title: String(localized: "Einheiten"),
                value: "\(weightUnit.symbol) · \(distanceUnit.symbol)",
                systemImage: "ruler.fill",
                tint: GravityColor.strength
            ) {
                DetailScreen(String(localized: "Einheiten")) {
                    unitsPanel
                }
                .panelIconStyle(.tinted)
            }
        }
    }

    private var unitsPanel: some View {
        GravityPanel(
            footer: "Gespeichert wird immer in kg und km. Die Umrechnung betrifft nur Anzeige und Eingabe."
        ) {
            PanelItem("Gewicht", systemImage: "scalemass.fill", tint: GravityColor.strength) {
                Picker("Gewicht", selection: $weightUnit) {
                    ForEach(WeightUnit.allCases) { Text($0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            PanelItem("Distanz", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", tint: GravityColor.cardio) {
                Picker("Distanz", selection: $distanceUnit) {
                    ForEach(DistanceUnit.allCases) { Text($0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
        }
    }

    /// Live-Vorschau: so sieht die Hauptaktion mit der gewählten Farbe aus.
    private var accentPreview: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text("Vorschau")
                .font(.gravity(.caption, weight: .semibold))
                .foregroundStyle(GravityColor.textTertiary)
            Label("Training starten", systemImage: "play.fill")
                .font(.gravity(.headline))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(accent.color, in: .capsule)
            MiniProgressBar(fraction: 0.6, color: accent.color, height: 6)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .animation(.snappy, value: accent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Vorschau der Akzentfarbe \(accent.name)"))
    }

    /// Farbwahl direkt in der Zeile statt auf einer Unterseite.
    private var accentRow: some View {
        VStack(spacing: 0) {
            PanelItem("Akzentfarbe", systemImage: "paintpalette.fill", tint: accent.color) {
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
            .padding(.top, GravitySpacing.xSmall)
            .gravityHaptic(.selection, trigger: accent)
        }
    }
}

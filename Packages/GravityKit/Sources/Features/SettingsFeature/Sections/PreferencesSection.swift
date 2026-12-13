import DesignSystem
import SwiftUI

/// Einheiten und Akzentfarbe (SE-01, SE-02).
struct PreferencesSection: View {
    @AppStorage(GravityUnits.weightKey) private var weightUnit = WeightUnit.kilograms
    @AppStorage(GravityUnits.distanceKey) private var distanceUnit = DistanceUnit.kilometers
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.red
    @AppStorage(ScreenBackdrop.starFieldSettingKey) private var showsStarField = true
    @AppStorage(SurfaceStyle.storageKey) private var surfaceStyle = SurfaceStyle.cornerMarks
    @AppStorage(FontChoice.storageKey) private var fontChoice = FontChoice.sora
    @AppStorage(BackdropTheme.storageKey) private var backdropTheme = BackdropTheme.oled
    @AppStorage(TabBarStyle.storageKey) private var tabBarStyle = TabBarStyle.glass
    @AppStorage(ListRowStyle.storageKey) private var listRowStyle = ListRowStyle.symbolOnly

    var body: some View {
        // Vorschau, Farbkreise, darunter Look und Einheiten (Variante 15A vom 09.12.2026).
        accentPreview
        GravityPanel {
            accentRow
        }
        GravityPanel(
            "Zum Ausprobieren",
            footer: "Design-Runde 4: Hintergrund, Schrift, Flächen, Tab-Leiste und Listen lassen sich hier umstellen. "
                + "Wenn du dich entschieden hast, bleibt nur die gewählte Variante übrig."
        ) {
            PanelPickerRow(
                title: String(localized: "Hintergrund"),
                systemImage: "moon.stars.fill",
                tint: GravityColor.highlight,
                selection: $backdropTheme
            ) {
                ForEach(BackdropTheme.allCases) { Text($0.title).tag($0) }
            }
            PanelPickerRow(
                title: String(localized: "Schrift"),
                systemImage: "textformat",
                tint: GravityColor.cardio,
                selection: $fontChoice
            ) {
                ForEach(FontChoice.allCases) { Text($0.title).tag($0) }
            }
            // Sofort sichtbar, ob die Schrift wirklich geladen ist.
            Text(fontChoice.isAvailable ? "Gravity · 12.450 kg · Bankdrücken" : "\(fontChoice.title) konnte nicht geladen werden.")
                .font(.gravity(.title3, weight: .semibold))
                .foregroundStyle(fontChoice.isAvailable ? GravityColor.textPrimary : GravityColor.Status.alert)
            PanelPickerRow(
                title: String(localized: "Flächen"),
                systemImage: "square.grid.2x2",
                tint: GravityColor.body,
                selection: $surfaceStyle.animation()
            ) {
                ForEach(SurfaceStyle.allCases) { Text($0.title).tag($0) }
            }
            PanelPickerRow(
                title: String(localized: "Tab-Leiste"),
                systemImage: "dock.rectangle",
                tint: GravityColor.occupancy,
                selection: $tabBarStyle
            ) {
                ForEach(TabBarStyle.allCases) { Text($0.title).tag($0) }
            }
            PanelPickerRow(
                title: String(localized: "Listen"),
                systemImage: "list.bullet",
                tint: GravityColor.strength,
                selection: $listRowStyle.animation()
            ) {
                ForEach(ListRowStyle.allCases) { Text($0.title).tag($0) }
            }
        }
        GravityPanel(
            footer: "Sternenhimmel an: Übersichten wie Home und Übungen liegen auf dem Sternenhimmel der Skills. Aus: einfarbiger Kopf wie vorher."
        ) {
            PanelToggleRow(
                title: String(localized: "Sternenhimmel"),
                systemImage: "sparkles",
                tint: GravityColor.highlight,
                isOn: $showsStarField.animation()
            )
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

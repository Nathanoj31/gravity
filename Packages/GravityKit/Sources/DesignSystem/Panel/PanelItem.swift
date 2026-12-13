import SwiftUI

// Zeilen-Bausteine für `GravityPanel`: farbiges Symbol links, Titel mit optionaler Unterzeile,
// rechts beliebiger Inhalt. Das Panel setzt Innenabstände und Trennlinien, die Zeilen bringen
// nur ihren Inhalt mit. Genutzt von Einstellungen, Suche, Training und allen Sheets.

/// Maße, die alle Panel-Zeilen teilen, damit Symbole bündig stehen.
public enum PanelMetrics {
    public static let iconSize: CGFloat = 30
    public static let rowMinHeight: CGFloat = 36
}

/// Darstellung von `PanelIcon`.
public enum PanelIconStyle: Sendable {
    /// Farbiges Symbol auf leicht getönter Fläche, z. B. in Auswertungen.
    case tinted
    /// Weißes Symbol auf voller Farbfläche wie bei Bevel, z. B. für Menüpunkte der Einstellungen.
    case filled
}

/// Aussehen von Listenzeilen und Menüs (Einstellungen › Darstellung › Listen), Design-Runde 4 Bereich 14.
///
/// Testphase vom 13.12.2026: Jonathan probiert C, E und F aus und entscheidet danach. Gilt für alle
/// `PanelIcon`s; E zeigt in `PanelLinkRow` den Wert als zweite Zeile, F macht Menüs zu Kacheln (`MenuTileGrid`).
public enum ListRowStyle: String, CaseIterable, Identifiable, Sendable {
    /// C: farbiges Symbol ohne Hintergrund.
    case symbolOnly
    /// E: zweizeilig, Symbol im farbigen Kontur-Kreis.
    case twoLine
    /// F: Menüs als 2-spaltige Kontur-Kacheln, sonst wie E einzeilig.
    case tiles

    /// UserDefaults-Schlüssel der Einstellung (Standard: `symbolOnly`).
    public static let storageKey = "settings.listRowStyle"

    public var id: String { rawValue }

    /// Name in den Einstellungen.
    public var title: String {
        switch self {
        case .symbolOnly: String(localized: "C · Nur Symbol")
        case .twoLine: String(localized: "E · Zweizeilig")
        case .tiles: String(localized: "F · Kacheln")
        }
    }
}

public extension EnvironmentValues {
    @Entry var panelIconStyle = PanelIconStyle.tinted
    /// Gewählter Listen-Stil, siehe `ListRowStyle`. Setzt die App einmal oben.
    @Entry var listRowStyle = ListRowStyle.symbolOnly
}

public extension View {
    /// Wählt die Darstellung aller `PanelIcon`s darunter.
    func panelIconStyle(_ style: PanelIconStyle) -> some View {
        environment(\.panelIconStyle, style)
    }
}

/// Farbiges Symbol auf getönter oder voller Fläche, z. B. links in einer Panel-Zeile.
public struct PanelIcon: View {
    private let systemImage: String
    private let tint: Color
    private let size: CGFloat

    @Environment(\.listRowStyle) private var listStyle

    public init(systemImage: String, tint: Color, size: CGFloat = PanelMetrics.iconSize) {
        self.systemImage = systemImage
        self.tint = tint
        self.size = size
    }

    // Seit Runde 4 ohne Farbfläche: entweder nur das farbige Symbol (C) oder im Kontur-Kreis (E, F).
    // `PanelIconStyle` (getönt/voll) gilt dafür nicht mehr.
    public var body: some View {
        let side = listStyle == .twoLine ? max(size, 34) : size
        Image(systemName: systemImage)
            .font(side > PanelMetrics.iconSize ? .body.weight(.semibold) : .subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: side, height: side)
            .overlay {
                if listStyle != .symbolOnly {
                    Circle().strokeBorder(tint.opacity(0.55), lineWidth: 1.5)
                }
            }
            .accessibilityHidden(true)
    }
}

/// Eine Panel-Zeile: Symbol, Titel mit optionaler Unterzeile, rechts beliebiger Inhalt.
public struct PanelItem<Trailing: View>: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String?
    private let tint: Color
    private let trailing: Trailing

    public init(
        _ title: String,
        subtitle: String? = nil,
        systemImage: String?,
        tint: Color,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.small) {
            if let systemImage {
                PanelIcon(systemImage: systemImage, tint: tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.gravity(.body))
                    .foregroundStyle(GravityColor.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            Spacer(minLength: GravitySpacing.xSmall)
            trailing
        }
        .frame(minHeight: PanelMetrics.rowMinHeight)
        .contentShape(.rect)
    }
}

public extension PanelItem where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, systemImage: String?, tint: Color) {
        self.init(title, subtitle: subtitle, systemImage: systemImage, tint: tint) { EmptyView() }
    }
}

/// Pfeil rechts in einer Zeile, die weiterführt.
public struct PanelChevron: View {
    public init() {}

    public var body: some View {
        Image(systemName: "chevron.right")
            .font(.gravity(.footnote, weight: .semibold))
            .foregroundStyle(GravityColor.textTertiary)
            .accessibilityHidden(true)
    }
}

/// Hinweis- oder Fehlertext als eigene Panel-Zeile.
public struct PanelNote: View {
    private let text: String
    private let systemImage: String?
    private let color: Color

    public init(text: String, systemImage: String? = nil, color: Color = GravityColor.textSecondary) {
        self.text = text
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.gravity(.footnote))
        .foregroundStyle(color)
    }
}

/// Kleiner Status-Chip, z. B. „Health“ verbunden oder nicht.
public struct StatusChip: View {
    private let title: String
    private let systemImage: String
    private let isActive: Bool
    private let color: Color

    public init(title: String, systemImage: String, isActive: Bool, color: Color = GravityColor.Status.success) {
        self.title = title
        self.systemImage = systemImage
        self.isActive = isActive
        self.color = color
    }

    public var body: some View {
        Label(title, systemImage: systemImage)
            .font(.gravity(.caption, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(isActive ? color : GravityColor.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isActive ? color.opacity(0.16) : GravityColor.surfaceElevated, in: .capsule)
    }
}

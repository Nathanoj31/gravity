import SwiftUI

/// Flache, breite Schnellzugriffs-Kachel nach Referenz 1 (design.md, Abschnitt 3.1):
/// links ein Icon, rechts ein kurzer Titel, leicht in der eigenen Farbe eingefärbt.
public struct QuickAccessTile: View {
    private let title: String
    private let systemImage: String
    private let color: Color

    @Environment(\.isInTileGrid) private var isInTileGrid

    public init(_ title: String, systemImage: String, color: Color) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.2), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
                .accessibilityHidden(true)

            Text(title)
                .font(GravityFont.quickAccessTitle)
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)
        }
        .padding(isInTileGrid ? GravitySpacing.small : GravitySpacing.xSmall)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(
            isInTileGrid ? Color.clear : color.opacity(0.12),
            in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous)
        )
        .background(
            isInTileGrid ? Color.clear : GravityColor.surface,
            in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous)
        )
        .contentShape(.rect(cornerRadius: GravityRadius.quickAccess))
    }
}

#Preview {
    TileGrid {
        QuickAccessTile("Freies Training", systemImage: "bolt.fill", color: GravityColor.accent)
        QuickAccessTile("Gewicht eintragen", systemImage: "scalemass.fill", color: GravityColor.body)
        QuickAccessTile("Cardio starten", systemImage: "figure.run", color: GravityColor.cardio)
        QuickAccessTile("Push", systemImage: "dumbbell.fill", color: GravityColor.strength)
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

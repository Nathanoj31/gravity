import SwiftUI

/// Ein Menüpunkt als Kontur-Kachel (Listen-Stil F): Symbol oben, darunter Titel und aktueller Stand.
public struct MenuTile: View {
    private let title: String
    private let value: String?
    private let valueColor: Color?
    private let systemImage: String
    private let tint: Color

    public init(title: String, value: String? = nil, valueColor: Color? = nil, systemImage: String, tint: Color) {
        self.title = title
        self.value = value
        self.valueColor = valueColor
        self.systemImage = systemImage
        self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Image(systemName: systemImage)
                .font(.gravity(.body, weight: .semibold))
                .foregroundStyle(tint)
                .frame(height: 24)
                .padding(.bottom, GravitySpacing.xxSmall)
                .accessibilityHidden(true)
            Text(title)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
            if let value {
                PanelValueText(value, color: valueColor)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .padding(GravitySpacing.small)
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(GravityColor.gridLine, lineWidth: 1.5)
        }
        .contentShape(.rect(cornerRadius: 14))
    }
}

/// Zwei Spalten `MenuTile`s mit Abschnittstitel, z. B. die Einstellungen im Listen-Stil F.
public struct MenuTileGrid<Content: View>: View {
    private let title: String?
    private let content: Content

    public init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            if let title {
                SectionTitle(title)
            }
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: GravitySpacing.xSmall), GridItem(.flexible(), spacing: GravitySpacing.xSmall)],
                spacing: GravitySpacing.xSmall
            ) {
                content
            }
        }
    }
}

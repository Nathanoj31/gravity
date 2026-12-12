import SwiftUI

/// Runder Schnellzugriff mit farbigem Symbol und kurzem Namen darunter (Home, Variante „Runde Knöpfe“).
///
/// Für eine Reihe gleichwertiger Abkürzungen; alle stehen nebeneinander sichtbar in `ActionCircleRow`.
/// Kurze Titel wählen (ein Wort), den vollen Namen über `accessibilityTitle` mitgeben.
public struct ActionCircle: View {
    private let title: String
    private let accessibilityTitle: String
    private let systemImage: String
    private let color: Color
    private let action: () -> Void

    public init(
        _ title: String,
        accessibilityTitle: String? = nil,
        systemImage: String,
        color: Color,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.accessibilityTitle = accessibilityTitle ?? title
        self.systemImage = systemImage
        self.color = color
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.gravity(.title3, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 54, height: 54)
                    .background(GravityColor.surface, in: .circle)
                    .overlay(Circle().strokeBorder(GravityColor.panelBorder, lineWidth: 1))
                Text(title)
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accessibilityTitle))
    }
}

/// Reihe von `ActionCircle`s, gleichmäßig über die Breite verteilt.
public struct ActionCircleRow<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
            content
        }
    }
}

#Preview {
    ActionCircleRow {
        ActionCircle("Frei", accessibilityTitle: "Freies Training", systemImage: "bolt.fill", color: GravityColor.Data.strength) {}
        ActionCircle("Pläne", systemImage: "list.bullet.rectangle.fill", color: GravityColor.Data.strength) {}
        ActionCircle("Gewicht", systemImage: "scalemass.fill", color: GravityColor.Data.body) {}
        ActionCircle("Cardio", systemImage: "figure.run", color: GravityColor.Data.cardio) {}
    }
    .padding()
    .background(GravityColor.background)
}

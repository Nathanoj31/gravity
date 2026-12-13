import SwiftUI

/// Runder Symbol-Knopf, z. B. für Pause oder Aktionen auf einer Übungskarte.
public struct RoundIconButton: View {
    private let title: String
    private let systemImage: String
    private let isActive: Bool
    private let action: () -> Void

    public init(_ title: String, systemImage: String, isActive: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isActive = isActive
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            RoundIconLabel(systemImage: systemImage, isActive: isActive)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Darstellung von `RoundIconButton`, auch als Label eines `Menu` nutzbar.
public struct RoundIconLabel: View {
    private let systemImage: String
    private let isActive: Bool

    public init(systemImage: String, isActive: Bool = false) {
        self.systemImage = systemImage
        self.isActive = isActive
    }

    public var body: some View {
        Image(systemName: systemImage)
            .font(.gravity(.body, weight: .semibold))
            .foregroundStyle(isActive ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.textPrimary))
            .frame(width: 40, height: 40)
            .overlay(Circle().strokeBorder(GravityColor.outline, lineWidth: 1.5))
            .contentShape(.circle)
    }
}

/// Kleiner Kapsel-Knopf mit Symbol, z. B. „Notiz hinzufügen“.
public struct ChipButton: View {
    private let title: String
    private let systemImage: String
    private let color: Color
    private let action: () -> Void

    public init(_ title: String, systemImage: String, color: Color = GravityColor.textPrimary, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(color)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, GravitySpacing.xSmall)
                .overlay(Capsule().strokeBorder(GravityColor.outline, lineWidth: 1.5))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Zwei große Kapsel-Knöpfe, die unten über dem Inhalt schweben, z. B. „Übung hinzufügen“ und „Fertig“.
public struct BottomActionBar: View {
    private let secondaryTitle: String
    private let primaryTitle: String
    private let isPrimaryEnabled: Bool
    private let secondary: () -> Void
    private let primary: () -> Void

    public init(
        secondary secondaryTitle: String,
        primary primaryTitle: String,
        isPrimaryEnabled: Bool = true,
        onSecondary secondary: @escaping () -> Void,
        onPrimary primary: @escaping () -> Void
    ) {
        self.secondaryTitle = secondaryTitle
        self.primaryTitle = primaryTitle
        self.isPrimaryEnabled = isPrimaryEnabled
        self.secondary = secondary
        self.primary = primary
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Button(action: secondary) {
                Text(secondaryTitle)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.gravityOutline)
            Button(action: primary) {
                Text(primaryTitle)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.gravityFilled)
            .disabled(!isPrimaryEnabled)
        }
        .font(.gravity(.headline))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .buttonBorderShape(.capsule)
        .padding(.horizontal, GravitySpacing.screenHorizontal)
        .padding(.top, GravitySpacing.xSmall)
        .padding(.bottom, GravitySpacing.xSmall)
        .background {
            LinearGradient(colors: [GravityColor.background.opacity(0), GravityColor.background], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
    }
}

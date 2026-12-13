import SwiftUI

/// Knopf-Stile von Gravity (Design-Runde 4, Variante 3C vom 13.12.2026):
/// die eine Hauptaktion rot gefüllt, alle anderen Knöpfe nur mit weißer Kontur, ohne Fläche.
public struct GravityFilledButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        GravityButtonBody(configuration: configuration, isFilled: true)
    }
}

/// Zweitknopf: weiße Kontur, transparente Fläche.
public struct GravityOutlineButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        GravityButtonBody(configuration: configuration, isFilled: false)
    }
}

public extension ButtonStyle where Self == GravityFilledButtonStyle {
    /// Hauptaktion: rote Kapsel.
    static var gravityFilled: GravityFilledButtonStyle { GravityFilledButtonStyle() }
}

public extension ButtonStyle where Self == GravityOutlineButtonStyle {
    /// Zweitknopf: Kapsel mit weißer Kontur.
    static var gravityOutline: GravityOutlineButtonStyle { GravityOutlineButtonStyle() }
}

private struct GravityButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isFilled: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.gravity(.headline))
            .foregroundStyle(GravityColor.textPrimary)
            .padding(.horizontal, GravitySpacing.medium)
            .frame(minHeight: 44)
            .background {
                if isFilled {
                    Capsule().fill(TintShapeStyle.tint)
                }
            }
            .overlay {
                if !isFilled {
                    Capsule().strokeBorder(GravityColor.outline, lineWidth: 1.5)
                }
            }
            .contentShape(.capsule)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

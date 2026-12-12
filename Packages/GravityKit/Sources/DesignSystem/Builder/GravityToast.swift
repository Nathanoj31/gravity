import SwiftUI

/// Kurze Bestätigung oben im Bild, z. B. „2 Übungen hinzugefügt“. Verschwindet nach zwei Sekunden.
public struct GravityToast: View {
    private let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var body: some View {
        Label(message, systemImage: "checkmark")
            .font(.gravity(.subheadline, weight: .semibold))
            .labelStyle(ToastLabelStyle())
            .padding(.horizontal, GravitySpacing.medium)
            .padding(.vertical, GravitySpacing.small)
            .glassEffect(.regular, in: .capsule)
            .accessibilityAddTraits(.isStaticText)
    }
}

private struct ToastLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: GravitySpacing.xSmall) {
            configuration.icon
                .foregroundStyle(GravityColor.positive)
            configuration.title
                .foregroundStyle(GravityColor.textPrimary)
        }
    }
}

public extension View {
    /// Zeigt `message` als Toast oben an und setzt sie danach wieder auf `nil`.
    func gravityToast(_ message: Binding<String?>) -> some View {
        overlay(alignment: .top) {
            if let text = message.wrappedValue {
                GravityToast(text)
                    .padding(.top, GravitySpacing.xSmall)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: text) {
                        try? await Task.sleep(for: .seconds(2))
                        withAnimation { message.wrappedValue = nil }
                    }
            }
        }
        .animation(.spring(duration: 0.35), value: message.wrappedValue)
    }
}

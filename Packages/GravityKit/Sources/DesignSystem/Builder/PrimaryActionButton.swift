import SwiftUI

/// Großer Kapsel-Knopf über die ganze Breite, z. B. „Training starten“ oder „Weiter“.
/// Hervorgehoben in der Akzentfarbe; `isProminent: false` für die zweite Wahl daneben.
public struct PrimaryActionButton: View {
    private let title: String
    private let systemImage: String?
    private let isProminent: Bool
    private let isWorking: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        systemImage: String? = nil,
        isProminent: Bool = true,
        isWorking: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isProminent = isProminent
        self.isWorking = isWorking
        self.action = action
    }

    public var body: some View {
        if isProminent {
            button.buttonStyle(.gravityFilled)
        } else {
            button.buttonStyle(.gravityOutline)
        }
    }

    private var button: some View {
        Button(action: action) {
            HStack(spacing: GravitySpacing.xSmall) {
                if isWorking {
                    ProgressView()
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
            .font(.gravity(.headline))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonBorderShape(.capsule)
        .disabled(isWorking)
    }
}

#Preview {
    VStack(spacing: 12) {
        PrimaryActionButton("Push starten", systemImage: "play.fill") {}
        PrimaryActionButton("Überspringen", isProminent: false) {}
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

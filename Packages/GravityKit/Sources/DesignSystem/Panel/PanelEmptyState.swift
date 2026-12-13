import SwiftUI

/// Leerer Zustand im Gravity-Look statt `ContentUnavailableView`: getöntes Symbol, Titel,
/// kurzer Hinweis und optional ein Knopf. Steht auf einer Panel-Fläche oder frei auf dem Hintergrund.
public struct PanelEmptyState: View {
    private let title: String
    private let message: String?
    private let systemImage: String
    private let tint: Color
    private let isFramed: Bool
    private let buttonTitle: String?
    private let action: (() -> Void)?

    /// - Parameter isFramed: `true` zeichnet eine eigene Panel-Fläche; `false` z. B. im Kopfbereich.
    public init(
        _ title: String,
        message: String? = nil,
        systemImage: String,
        tint: Color = GravityColor.textSecondary,
        isFramed: Bool = true,
        buttonTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.tint = tint
        self.isFramed = isFramed
        self.buttonTitle = buttonTitle
        self.action = action
    }

    public var body: some View {
        if isFramed {
            content.panelSurface()
        } else {
            content
        }
    }

    private var content: some View {
        VStack(spacing: GravitySpacing.small) {
            Image(systemName: systemImage)
                .font(.gravity(.title2, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 56, height: 56)
                .background(tint.opacity(0.16), in: .circle)
                .accessibilityHidden(true)
            VStack(spacing: GravitySpacing.xxSmall) {
                Text(title)
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                if let message {
                    Text(message)
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if let buttonTitle, let action {
                Button(action: action) {
                    Text(buttonTitle)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .padding(.horizontal, GravitySpacing.small)
                        .frame(minHeight: 36)
                }
                .buttonStyle(.gravityOutline)
                .buttonBorderShape(.capsule)
                .padding(.top, GravitySpacing.xxSmall)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GravitySpacing.large)
        .padding(.horizontal, GravitySpacing.medium)
    }
}

#Preview {
    VStack(spacing: 24) {
        PanelEmptyState(
            "Noch keine Pläne",
            message: "Lege einen Plan mit Trainingstagen an, z. B. Push/Pull/Beine.",
            systemImage: "list.bullet.rectangle",
            tint: GravityColor.strength,
            buttonTitle: "Plan anlegen"
        ) {}
        PanelEmptyState("Keine Treffer", message: "Für „Bankdrücken“ gibt es nichts.", systemImage: "magnifyingglass", isFramed: false)
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

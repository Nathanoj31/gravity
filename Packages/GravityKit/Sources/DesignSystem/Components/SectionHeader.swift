import SwiftUI

/// Abschnittsüberschrift links, optional eine Aktion rechts (design.md, Abschnitt 3.2):
/// als Text wie „Bearbeiten“ oder mit `systemImage` als runder Knopf wie bei Bevel („+“).
public struct SectionHeader: View {
    private let title: String
    private let actionTitle: String
    private let systemImage: String?
    private let action: (() -> Void)?

    public init(_ title: String, actionTitle: String = "Bearbeiten", systemImage: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(GravityFont.sectionTitle)
                .foregroundStyle(GravityColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                if let systemImage {
                    Button(actionTitle, systemImage: systemImage, action: action)
                        .labelStyle(.iconOnly)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                } else {
                    // Bevel: dezenter, unterstrichener Textlink in Grau.
                    Button(action: action) {
                        Text(actionTitle).underline()
                    }
                    .font(.callout)
                    .foregroundStyle(GravityColor.textTertiary)
                }
            }
        }
    }
}

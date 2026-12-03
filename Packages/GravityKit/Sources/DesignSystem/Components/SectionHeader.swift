import SwiftUI

/// Abschnittsüberschrift links, optional „Bearbeiten“ rechts (design.md, Abschnitt 3.2).
public struct SectionHeader: View {
    private let title: String
    private let actionTitle: String
    private let action: (() -> Void)?

    public init(_ title: String, actionTitle: String = "Bearbeiten", action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(GravityFont.sectionTitle)
                .foregroundStyle(GravityColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.medium))
            }
        }
    }
}

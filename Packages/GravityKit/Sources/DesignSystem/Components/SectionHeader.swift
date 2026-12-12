import SwiftUI

/// Abschnittsüberschrift links, optional eine Aktion rechts (design.md, Abschnitt 3.2):
/// als Text wie „Bearbeiten“ oder mit `systemImage` als runder Knopf wie bei Bevel („+“).
/// Mit `icon` steht ein Symbol vor dem Titel; nur im Skill-Baum (Jonathan will sonst keine Symbole vor Überschriften).
public struct SectionHeader: View {
    private let title: String
    private let icon: String?
    private let actionTitle: String
    private let systemImage: String?
    private let action: (() -> Void)?

    public init(
        _ title: String,
        icon: String? = nil,
        actionTitle: String = "Bearbeiten",
        systemImage: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.icon = icon
        self.actionTitle = actionTitle
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        HStack(alignment: .center) {
            SectionTitle(title, icon: icon)
            Spacer()
            if let action {
                if let systemImage {
                    Button(actionTitle, systemImage: systemImage, action: action)
                        .labelStyle(.iconOnly)
                        .font(.gravity(.body, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                } else {
                    // Bevel: dezenter, unterstrichener Textlink in Grau.
                    Button(action: action) {
                        Text(actionTitle).underline()
                    }
                    .font(.gravity(.callout))
                    .foregroundStyle(GravityColor.textTertiary)
                }
            }
        }
    }
}

/// Nur der Titel eines Abschnitts, optional mit Symbol davor. Auch für Abschnittsköpfe in `GravityList`.
public struct SectionTitle: View {
    private let title: String
    private let icon: String?

    public init(_ title: String, icon: String? = nil) {
        self.title = title
        self.icon = icon
    }

    public var body: some View {
        Group {
            if let icon {
                Label(title, systemImage: icon)
            } else {
                Text(title)
            }
        }
        .font(GravityFont.sectionTitle)
        .foregroundStyle(GravityColor.textPrimary)
        .textCase(nil)
        .accessibilityAddTraits(.isHeader)
    }
}

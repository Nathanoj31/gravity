import DesignSystem
import SwiftUI

/// Körper-Tab: Gewicht, Maße, Regeneration und Schmerznotizen (requirements.md, Abschnitt 2.2).
///
/// Stand M0: Platzhalter. Inhalte folgen in M4.
public struct BodyView: View {
    public init() {}

    public var body: some View {
        GravityScreen("Körper") {
            ContentUnavailableView(
                "Noch keine Körperdaten",
                systemImage: "figure.stand",
                description: Text("Körpergewicht, Maße und Muskelregeneration erscheinen hier.")
            )
            .padding(.top, GravitySpacing.xLarge)
        }
    }
}

#Preview {
    NavigationStack {
        BodyView()
    }
    .gravityTheme()
}

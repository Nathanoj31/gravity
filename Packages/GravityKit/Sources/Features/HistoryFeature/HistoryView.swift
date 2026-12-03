import DesignSystem
import SwiftUI

/// Verlauf-Tab: vergangene Trainings und Auswertungen (requirements.md, Abschnitt 2.2).
///
/// Stand M0: Platzhalter. Die Verlauf-Liste folgt in M1, Auswertungen in M5.
public struct HistoryView: View {
    public init() {}

    public var body: some View {
        GravityScreen("Verlauf") {
            ContentUnavailableView(
                "Noch keine Trainings",
                systemImage: "calendar",
                description: Text("Abgeschlossene Trainings und Auswertungen erscheinen hier.")
            )
            .padding(.top, GravitySpacing.xLarge)
        }
    }
}

#Preview {
    NavigationStack {
        HistoryView()
    }
    .gravityTheme()
}

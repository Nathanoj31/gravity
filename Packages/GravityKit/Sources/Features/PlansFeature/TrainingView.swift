import DesignSystem
import SwiftUI

/// Training-Tab: Pläne, Splits, Mesozyklen, Vorlagen und Übungen (requirements.md, Abschnitt 2.2).
///
/// Stand M0: Platzhalter. Freies Training und Übungen folgen in M1, Pläne in M3.
public struct TrainingView: View {
    public init() {}

    public var body: some View {
        GravityScreen("Training") {
            ContentUnavailableView(
                "Noch keine Pläne",
                systemImage: "dumbbell",
                description: Text("Hier startest du bald Trainings, frei oder nach Plan.")
            )
            .padding(.top, GravitySpacing.xLarge)
        }
    }
}

#Preview {
    NavigationStack {
        TrainingView()
    }
    .gravityTheme()
}

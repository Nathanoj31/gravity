import DesignSystem
import SwiftUI

/// Schnellsuche über Übungen, Pläne und vergangene Trainings (NAV-02).
///
/// Stand M0: Suchfeld ohne Ergebnisse. Die Suche über echte Daten folgt in M1.
public struct SearchView: View {
    @State private var query = ""

    public init() {}

    public var body: some View {
        Group {
            if query.isEmpty {
                ContentUnavailableView(
                    "Schnellsuche",
                    systemImage: "magnifyingglass",
                    description: Text("Übungen, Pläne und vergangene Trainings finden.")
                )
            } else {
                ContentUnavailableView.search(text: query)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GravityColor.background)
        .navigationTitle("Suche")
        .searchable(text: $query, prompt: "Übungen, Pläne, Trainings")
    }
}

#Preview {
    NavigationStack {
        SearchView()
    }
    .gravityTheme()
}

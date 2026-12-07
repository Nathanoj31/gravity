import DesignSystem
import SwiftUI

/// Zentraler Bearbeiten-Modus des Dashboards: Abschnitte und Kacheln ein- und ausblenden, sortieren
/// und nachlesen, was jede Kachel bedeutet (AN-01).
struct DashboardEditor: View {
    @Binding var layout: DashboardLayout
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            GravityList {
                Section {
                    ForEach(layout.orderedSections) { section in
                        Toggle(section.title, isOn: sectionBinding(section))
                    }
                    .onMove { layout.moveSections(offsets: $0, to: $1) }
                } header: {
                    Text("Abschnitte")
                } footer: {
                    Text("Zum Sortieren gedrückt halten und ziehen. Unter jeder Kachel steht, was sie zeigt.")
                }

                ForEach(layout.orderedSections) { section in
                    Section(section.title) {
                        ForEach(layout.tiles(in: section, from: DashboardTiles.all, includeHidden: true), id: \.id) { tile in
                            Toggle(isOn: tileBinding(tile.id)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tile.title)
                                    Text(tile.summary)
                                        .font(.caption)
                                        .foregroundStyle(GravityColor.textSecondary)
                                }
                            }
                        }
                        .onMove { layout.moveTiles(in: section, from: DashboardTiles.all, offsets: $0, to: $1) }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Dashboard bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Zurücksetzen") { layout = DashboardLayout() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .gravitySheet()
    }

    private func sectionBinding(_ section: DashboardSection) -> Binding<Bool> {
        Binding { !layout.hiddenSections.contains(section) } set: { _ in layout.toggle(section: section) }
    }

    private func tileBinding(_ id: String) -> Binding<Bool> {
        Binding { !layout.hiddenTiles.contains(id) } set: { _ in layout.toggle(tile: id) }
    }
}

import DesignSystem
import SwiftUI

/// „Bearbeiten“ des Dashboards: Abschnitte und Kacheln ein- und ausblenden und sortieren (AN-01).
struct DashboardEditor: View {
    @Binding var layout: DashboardLayout
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(layout.orderedSections) { section in
                        Toggle(section.title, isOn: sectionBinding(section))
                    }
                    .onMove { layout.moveSections(offsets: $0, to: $1) }
                } header: {
                    Text("Abschnitte")
                } footer: {
                    Text("Zum Sortieren gedrückt halten und ziehen.")
                }

                ForEach(layout.orderedSections) { section in
                    Section(section.title) {
                        ForEach(layout.tiles(in: section, from: DashboardTiles.all, includeHidden: true), id: \.id) { tile in
                            Toggle(tile.title, isOn: tileBinding(tile.id))
                        }
                        .onMove { layout.moveTiles(in: section, from: DashboardTiles.all, offsets: $0, to: $1) }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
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
        .gravityTheme()
    }

    private func sectionBinding(_ section: DashboardSection) -> Binding<Bool> {
        Binding { !layout.hiddenSections.contains(section) } set: { _ in layout.toggle(section: section) }
    }

    private func tileBinding(_ id: String) -> Binding<Bool> {
        Binding { !layout.hiddenTiles.contains(id) } set: { _ in layout.toggle(tile: id) }
    }
}

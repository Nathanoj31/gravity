import DesignSystem
import SwiftUI

/// Kacheln von Home als Reiter (Design-Review 15.12.2026, Variante 1C): Eine Pillen-Reihe wählt den Bereich
/// (Kraft, Regelmäßig, Körper …), darunter stehen nur dessen Kacheln. So bleibt Home kurz, und jede Kennzahl
/// ist einen Tipp entfernt. Seitlich wischen über den Kacheln wechselt zum Nachbarbereich.
/// Die Bereitschaft gehört zu „Heute“ und steht deshalb immer über den Reitern.
@MainActor
struct DashboardSectionTabs<TileContent: View>: View {
    typealias Entry = (section: DashboardSection, tiles: [any DashboardTile])

    /// Sichtbare Bereiche mit ihren Kacheln, in der Reihenfolge aus „Dashboard anpassen“.
    let sections: [Entry]
    @ViewBuilder let tileView: (any DashboardTile) -> TileContent

    /// Zuletzt gewählter Bereich; bleibt beim nächsten Öffnen stehen.
    @AppStorage("dashboard.selectedSection") private var selectedRaw = DashboardSection.strength.rawValue

    var body: some View {
        let pinned = sections.first { $0.section == .readiness }
        let tabs = sections.filter { $0.section != .readiness }
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            if let pinned {
                tileStack(pinned.tiles)
            }
            if let current = current(in: tabs) {
                if tabs.count > 1 {
                    PillSelector(tabs.map(\.section), selection: selection(in: tabs)) { $0.shortTitle }
                }
                tileStack(current.tiles)
                    .id(current.section)
                    .transition(.opacity)
                    .contentShape(.rect)
                    .simultaneousGesture(swipe(in: tabs))
            }
        }
    }

    /// Breite Kacheln über dem Raster, der Rest zu zweit nebeneinander.
    private func tileStack(_ tiles: [any DashboardTile]) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.tileGap) {
            ForEach(tiles.filter(\.isWide), id: \.id) { tile in
                tileView(tile)
            }
            let regular = tiles.filter { !$0.isWide }
            if !regular.isEmpty {
                TileGrid {
                    ForEach(regular, id: \.id) { tile in
                        tileView(tile)
                    }
                }
            }
        }
    }

    /// Gewählter Bereich; ist er ausgeblendet oder leer, der erste sichtbare.
    private func current(in tabs: [Entry]) -> Entry? {
        tabs.first { $0.section.rawValue == selectedRaw } ?? tabs.first
    }

    private func selection(in tabs: [Entry]) -> Binding<DashboardSection> {
        Binding {
            current(in: tabs)?.section ?? .strength
        } set: { section in
            selectedRaw = section.rawValue
        }
    }

    /// Waagerechtes Wischen blättert einen Bereich weiter; senkrechtes Scrollen bleibt unberührt.
    private func swipe(in tabs: [Entry]) -> some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let width = value.translation.width
                guard abs(width) > 60, abs(width) > abs(value.translation.height) * 1.5,
                      let index = tabs.firstIndex(where: { $0.section == current(in: tabs)?.section }) else { return }
                let next = width < 0 ? index + 1 : index - 1
                guard tabs.indices.contains(next) else { return }
                withAnimation(.snappy) { selectedRaw = tabs[next].section.rawValue }
            }
    }
}

extension DashboardSection {
    /// Kurzer Name für die Reiter auf Home.
    var shortTitle: String {
        switch self {
        case .readiness: "Bereitschaft"
        case .strength: "Kraft"
        case .consistency: "Regelmäßig"
        case .body: "Körper"
        case .cardio: "Cardio"
        case .fitness: "Herz"
        case .nutritionSleep: "Ernährung"
        }
    }
}

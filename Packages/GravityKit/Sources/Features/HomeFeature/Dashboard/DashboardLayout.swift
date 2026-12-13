import Foundation
import SwiftUI

/// Sichtbarkeit und Reihenfolge von Abschnitten und Kacheln (AN-01).
///
/// Unbekannte Kennungen (z. B. nach dem Entfernen einer Kachel) werden ignoriert, neue Kacheln
/// erscheinen automatisch am Ende ihres Abschnitts.
struct DashboardLayout: Codable, Equatable {
    var sectionOrder: [DashboardSection] = DashboardSection.allCases
    var tileOrder: [String] = []
    var hiddenTiles: Set<String> = []
    var hiddenSections: Set<DashboardSection> = []

    static let storageKey = "dashboard.layout"

    /// Sichtbare Abschnitte in gespeicherter Reihenfolge, fehlende am Ende. Ausnahme: Die später ergänzte
    /// Bereitschaft kommt nach oben, auch wenn schon eine Reihenfolge gespeichert ist.
    var orderedSections: [DashboardSection] {
        let known = sectionOrder.filter { DashboardSection.allCases.contains($0) }
        let missing = DashboardSection.allCases.filter { !known.contains($0) }
        let leading = missing.filter { $0 == .readiness }
        return leading + known + missing.filter { $0 != .readiness }
    }

    /// Kacheln eines Abschnitts in gespeicherter Reihenfolge, neue am Ende.
    @MainActor
    func tiles(in section: DashboardSection, from all: [any DashboardTile], includeHidden: Bool = false) -> [any DashboardTile] {
        let inSection = all.filter { $0.section == section && (includeHidden || !hiddenTiles.contains($0.id)) }
        return inSection.sorted { lhs, rhs in
            (tileOrder.firstIndex(of: lhs.id) ?? Int.max) < (tileOrder.firstIndex(of: rhs.id) ?? Int.max)
        }
    }

    /// Verschiebt Kacheln innerhalb eines Abschnitts.
    @MainActor
    mutating func moveTiles(in section: DashboardSection, from all: [any DashboardTile], offsets: IndexSet, to destination: Int) {
        var ids = tiles(in: section, from: all, includeHidden: true).map(\.id)
        ids.move(fromOffsets: offsets, toOffset: destination)
        let others = tileOrder.filter { !ids.contains($0) }
        tileOrder = others + ids
    }

    mutating func moveSections(offsets: IndexSet, to destination: Int) {
        var sections = orderedSections
        sections.move(fromOffsets: offsets, toOffset: destination)
        sectionOrder = sections
    }

    mutating func toggle(tile id: String) {
        if hiddenTiles.contains(id) {
            hiddenTiles.remove(id)
        } else {
            hiddenTiles.insert(id)
        }
    }

    mutating func toggle(section: DashboardSection) {
        if hiddenSections.contains(section) {
            hiddenSections.remove(section)
        } else {
            hiddenSections.insert(section)
        }
    }

    // MARK: - Speichern

    static func load(from defaults: UserDefaults = .standard) -> DashboardLayout {
        guard let data = defaults.data(forKey: storageKey),
              let layout = try? JSONDecoder().decode(DashboardLayout.self, from: data) else { return DashboardLayout() }
        return layout
    }

    func save(to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}

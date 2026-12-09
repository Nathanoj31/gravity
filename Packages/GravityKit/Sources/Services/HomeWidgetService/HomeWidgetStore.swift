import Foundation
import WidgetKit

/// Gemeinsamer Speicher von App und Home-Widget (SY-06) über eine App Group.
///
/// Die Kennung der App Group steht in der Info.plist (`GravityAppGroup`, aus `GRAVITY_APP_GROUP_ID`
/// in Config/Base.xcconfig). Fehlt die Berechtigung (z. B. `GRAVITY_APP_GROUP = NO`), ist
/// `isAvailable` falsch: Die App schreibt dann nichts, und das Widget bittet darum, Gravity zu öffnen.
public struct HomeWidgetStore: Sendable {
    /// Art des Widgets für `WidgetCenter`; muss zur Widget-Konfiguration in der Extension passen.
    public static let widgetKind = "GravityHomeWidget"
    /// Weitere Widgets zur Auswahl (Jonathan wollte alle Varianten selbst aussuchen können).
    public static let upNextWidgetKind = "GravityUpNextWidget"
    public static let weekWidgetKind = "GravityWeekWidget"
    public static let occupancyWidgetKind = "GravityOccupancyWidget"
    static let snapshotKey = "homeWidget.snapshot"
    public static let infoPlistKey = "GravityAppGroup"

    private let groupID: String?

    /// - Parameter groupID: App Group; Standard ist der Wert aus der Info.plist.
    public init(groupID: String? = Bundle.main.object(forInfoDictionaryKey: HomeWidgetStore.infoPlistKey) as? String) {
        self.groupID = groupID?.isEmpty == false ? groupID : nil
    }

    /// Ob die App Group eingerichtet ist und App und Widget wirklich denselben Bereich sehen.
    public var isAvailable: Bool {
        guard let groupID else { return false }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil
    }

    private var defaults: UserDefaults? {
        guard isAvailable, let groupID else { return nil }
        return UserDefaults(suiteName: groupID)
    }

    public func load() -> HomeWidgetSnapshot? {
        guard let data = defaults?.data(forKey: Self.snapshotKey) else { return nil }
        return try? JSONDecoder().decode(HomeWidgetSnapshot.self, from: data)
    }

    /// Speichert den Stand und lässt das Widget neu zeichnen, aber nur, wenn sich etwas geändert hat
    /// (WidgetKit begrenzt, wie oft Widgets neu laden dürfen).
    public func save(_ snapshot: HomeWidgetSnapshot) {
        guard let defaults else { return }
        var comparable = load()
        comparable?.updatedAt = snapshot.updatedAt
        guard comparable != snapshot, let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.snapshotKey)
        // Alle Widgets (Überblick, Heute, Wochenziel, Auslastung) lesen denselben Stand.
        WidgetCenter.shared.reloadAllTimelines()
    }
}

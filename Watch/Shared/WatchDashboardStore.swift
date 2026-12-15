import Foundation
import WatchLink
import WidgetKit

/// Letzter Überblick vom iPhone auf der Uhr: für die App (sofort beim Öffnen da) und die Komplikationen.
///
/// Mit App Group (Info.plist `GravityAppGroup`) lesen App und Komplikationen denselben Stand; ohne speichert
/// die App nur für sich, und die Komplikationen bitten darum, Gravity einmal zu öffnen.
struct WatchDashboardStore {
    static let key = "watch.dashboard"
    static let gtgKey = "watch.gtg"
    static let infoPlistKey = "GravityAppGroup"

    private let defaults: UserDefaults?
    /// Ob App und Komplikationen denselben Speicher sehen.
    let isShared: Bool

    init(groupID: String? = Bundle.main.object(forInfoDictionaryKey: WatchDashboardStore.infoPlistKey) as? String) {
        if let groupID, !groupID.isEmpty,
           FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil {
            defaults = UserDefaults(suiteName: groupID)
            isShared = true
        } else {
            defaults = .standard
            isShared = false
        }
    }

    func load() -> WatchDashboard? {
        defaults?.data(forKey: Self.key).flatMap(WatchDashboard.init(data:))
    }

    /// Speichert und lädt die Komplikationen neu, aber nur bei echten Änderungen (WidgetKit begrenzt das Neuladen).
    func save(_ dashboard: WatchDashboard) {
        var comparable = load()
        comparable?.updatedAt = dashboard.updatedAt
        guard comparable != dashboard, let data = dashboard.encoded() else { return }
        defaults?.set(data, forKey: Self.key)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// GtG-Stand für den Überblick in der Komplikation.
    func loadGtG() -> WatchGtGState? {
        defaults?.data(forKey: Self.gtgKey).flatMap { try? JSONDecoder().decode(WatchGtGState.self, from: $0) }
    }

    func save(_ gtg: WatchGtGState) {
        guard gtg != loadGtG(), let data = try? JSONEncoder().encode(gtg) else { return }
        defaults?.set(data, forKey: Self.gtgKey)
        WidgetCenter.shared.reloadTimelines(ofKind: "GravityWatchOverview")
    }
}

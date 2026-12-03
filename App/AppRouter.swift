import Foundation
import HomeFeature
import Observation

/// Die Tabs der Pill-Navigation (NAV-01) plus die Schnellsuche (NAV-02).
enum AppTab: Hashable {
    case home
    case training
    case history
    case body
    case search
}

/// Bildschirme, die als Sheet über den Tabs erscheinen.
enum AppSheet: String, Identifiable {
    case settings

    var id: String { rawValue }
}

/// Ziele, die von überall angesteuert werden können: aus Features, Deep Links
/// (`gravity://training`) und später App Intents (SY-03).
enum AppRoute: Equatable {
    case tab(AppTab)
    case settings

    static let urlScheme = "gravity"

    /// Liest Deep Links wie `gravity://home`, `gravity://search` oder `gravity://settings`.
    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.urlScheme, let host = url.host()?.lowercased() else { return nil }
        switch host {
        case "home": self = .tab(.home)
        case "training": self = .tab(.training)
        case "history", "verlauf": self = .tab(.history)
        case "body", "koerper": self = .tab(.body)
        case "search", "suche": self = .tab(.search)
        case "settings", "einstellungen": self = .settings
        default: return nil
        }
    }
}

/// Zentrale Navigation. Features kennen sich nicht gegenseitig; sie melden Absichten
/// (z. B. `HomeAction`), und der Router übersetzt sie in Routen.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var presentedSheet: AppSheet?

    func navigate(to route: AppRoute) {
        switch route {
        case .tab(let tab):
            presentedSheet = nil
            selectedTab = tab
        case .settings:
            presentedSheet = .settings
        }
    }

    func handle(url: URL) {
        guard let route = AppRoute(url: url) else { return }
        navigate(to: route)
    }

    func handle(_ action: HomeAction) {
        switch action {
        case .startFreeWorkout, .startCardio, .openPlans:
            navigate(to: .tab(.training))
        case .logBodyWeight:
            navigate(to: .tab(.body))
        }
    }
}

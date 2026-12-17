import Foundation

/// Seiten der Watch-App ohne Training, auch als Ziel eines Komplikations-Tipps (`gravitywatch://<seite>`).
enum WatchPage: String, CaseIterable, Hashable {
    case today = "heute"
    case week = "woche"
    case gym
    case gtg
    case last = "zuletzt"
}

enum WatchPageLink {
    static let scheme = "gravitywatch"

    static func url(_ page: WatchPage) -> URL? {
        URL(string: "\(scheme)://\(page.rawValue)")
    }

    static func page(from url: URL) -> WatchPage? {
        guard url.scheme == scheme, let host = url.host() else { return nil }
        return WatchPage(rawValue: host)
    }
}

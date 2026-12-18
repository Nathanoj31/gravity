import Foundation

/// Gemeinsamer Stand aller Abrufe von fitnessfirst.de: letzte Antwort und Pause nach einer Sperre.
///
/// Die Website hat eine Firewall (Cloudflare). App, Widgets und Watch-Komplikationen laufen in eigenen
/// Prozessen; ohne gemeinsamen Speicher fragt jeder für sich ab. Über die App Group (Info.plist
/// `GravityAppGroup`) teilen sie sich darum Zwischenspeicher und Pause. Ohne App Group gilt der
/// Standardbereich, also nur innerhalb eines Prozesses.
public struct FitnessFirstStore: Sendable {
    /// So lange ruht jeder Abruf, wenn die Website mit 403, 429 oder 503 antwortet.
    public static let pauseAfterBlock: TimeInterval = 12 * 60 * 60
    public static let infoPlistKey = "GravityAppGroup"
    static let pausedUntilKey = "fitnessfirst.pausedUntil"

    /// `UserDefaults` ist nicht `Sendable`: darum nur der Name der Suite (`nil` = Standard).
    public let suiteName: String?

    public init(suiteName: String?) {
        self.suiteName = suiteName
    }

    /// App Group der App bzw. Extension, sonst der Standardbereich.
    public static var appGroup: FitnessFirstStore {
        let groupID = Bundle.main.object(forInfoDictionaryKey: infoPlistKey) as? String
        guard let groupID, !groupID.isEmpty,
              FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil
        else { return FitnessFirstStore(suiteName: nil) }
        return FitnessFirstStore(suiteName: groupID)
    }

    var defaults: UserDefaults {
        suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    /// Ob gerade eine Pause nach einer Sperre läuft.
    public func isPaused(at date: Date) -> Bool {
        guard let until = defaults.object(forKey: Self.pausedUntilKey) as? Date else { return false }
        return date < until
    }

    /// Merkt sich eine Sperre (403, 429, 503) und pausiert dann alle Abrufe.
    /// - Returns: `true`, wenn die Antwort eine Sperre war.
    @discardableResult
    public func register(_ response: URLResponse, at date: Date) -> Bool {
        guard let http = response as? HTTPURLResponse, Self.isBlock(http.statusCode) else { return false }
        defaults.set(date.addingTimeInterval(Self.pauseAfterBlock), forKey: Self.pausedUntilKey)
        return true
    }

    static func isBlock(_ statusCode: Int) -> Bool {
        [403, 429, 503].contains(statusCode)
    }
}

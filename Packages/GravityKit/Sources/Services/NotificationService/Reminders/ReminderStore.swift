import Domain
import Foundation

/// Speichert Erinnerungs-Einstellungen und das Erledigt-Protokoll.
@MainActor
public protocol ReminderStoring: AnyObject {
    func loadSettings() -> ReminderSettings
    func save(_ settings: ReminderSettings)
    func loadLog() -> ReminderLog
    func save(_ log: ReminderLog)
}

/// Ablage in UserDefaults als JSON.
@MainActor
public final class UserDefaultsReminderStore: ReminderStoring {
    public static let settingsKey = "reminders.settings"
    public static let logKey = "reminders.log"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadSettings() -> ReminderSettings {
        decode(ReminderSettings.self, key: Self.settingsKey) ?? ReminderSettings()
    }

    public func save(_ settings: ReminderSettings) {
        encode(settings, key: Self.settingsKey)
    }

    public func loadLog() -> ReminderLog {
        decode(ReminderLog.self, key: Self.logKey) ?? ReminderLog()
    }

    public func save(_ log: ReminderLog) {
        encode(log, key: Self.logKey)
    }

    private func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func encode(_ value: some Encodable, key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}

/// Für Tests und Previews.
@MainActor
public final class InMemoryReminderStore: ReminderStoring {
    public var settings: ReminderSettings
    public var log: ReminderLog

    public init(settings: ReminderSettings = ReminderSettings(), log: ReminderLog = ReminderLog()) {
        self.settings = settings
        self.log = log
    }

    public func loadSettings() -> ReminderSettings { settings }
    public func save(_ settings: ReminderSettings) { self.settings = settings }
    public func loadLog() -> ReminderLog { log }
    public func save(_ log: ReminderLog) { self.log = log }
}

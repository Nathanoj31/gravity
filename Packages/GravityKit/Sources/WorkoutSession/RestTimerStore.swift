import Domain
import Foundation

/// Gespeicherter Pausentimer, damit er Neustart und Absturz übersteht (WO-11, WO-22).
public struct StoredRestTimer: Hashable, Codable, Sendable {
    public let workoutID: UUID
    public let timer: RestTimer

    public init(workoutID: UUID, timer: RestTimer) {
        self.workoutID = workoutID
        self.timer = timer
    }
}

@MainActor
public protocol RestTimerStore: AnyObject {
    func load() -> StoredRestTimer?
    func save(_ timer: StoredRestTimer?)
}

/// Speichert den Pausentimer in den `UserDefaults`. Er ist nur kurzlebiger Sitzungszustand
/// und gehört deshalb nicht ins Datenmodell.
@MainActor
public final class UserDefaultsRestTimerStore: RestTimerStore {
    private static let key = "workoutSession.restTimer"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> StoredRestTimer? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(StoredRestTimer.self, from: data)
    }

    public func save(_ timer: StoredRestTimer?) {
        guard let timer, let data = try? JSONEncoder().encode(timer) else {
            defaults.removeObject(forKey: Self.key)
            return
        }
        defaults.set(data, forKey: Self.key)
    }
}

/// Attrappe für Previews und Tests.
@MainActor
public final class InMemoryRestTimerStore: RestTimerStore {
    private var stored: StoredRestTimer?

    public init(_ stored: StoredRestTimer? = nil) {
        self.stored = stored
    }

    public func load() -> StoredRestTimer? {
        stored
    }

    public func save(_ timer: StoredRestTimer?) {
        stored = timer
    }
}

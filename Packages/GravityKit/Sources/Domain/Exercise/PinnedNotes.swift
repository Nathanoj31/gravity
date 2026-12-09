import Foundation

/// Angeheftete Übungs-Notizen wie „Griff enger“ (EX-13): Sie stehen im Training oben an der Übung,
/// bis man sie abhakt. Abhaken löscht die Notiz, weil sie ihren Zweck erfüllt hat.
///
/// Gespeichert werden nur die IDs der Notizen als Text in `UserDefaults` (`storageKey`), damit Views sie per
/// `@AppStorage` beobachten können und kein Schema-Wechsel nötig ist.
public struct PinnedNotes: Hashable, Sendable {
    public static let storageKey = "exerciseNotes.pinned"

    public private(set) var ids: Set<UUID>

    public init(ids: Set<UUID> = []) {
        self.ids = ids
    }

    /// Liest den gespeicherten Text: UUIDs, durch Komma getrennt.
    public init(storage: String) {
        ids = Set(storage.split(separator: ",").compactMap { UUID(uuidString: String($0)) })
    }

    public static func load(from defaults: UserDefaults = .standard) -> PinnedNotes {
        PinnedNotes(storage: defaults.string(forKey: storageKey) ?? "")
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(storage, forKey: Self.storageKey)
    }

    public var storage: String {
        ids.map(\.uuidString).sorted().joined(separator: ",")
    }

    public func contains(_ id: UUID) -> Bool {
        ids.contains(id)
    }

    public mutating func set(_ isPinned: Bool, for id: UUID) {
        if isPinned {
            ids.insert(id)
        } else {
            ids.remove(id)
        }
    }

    /// Entfernt IDs von Notizen, die es nicht mehr gibt.
    public mutating func keep(only existing: Set<UUID>) {
        ids.formIntersection(existing)
    }
}

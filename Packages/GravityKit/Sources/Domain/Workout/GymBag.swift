import Foundation

/// Gym-Tasche: kurze Packliste vor dem Training (WO-32), z. B. Kopfhörer, Gürtel, Kreide.
///
/// Ein Gegenstand gilt immer oder nur an bestimmten Plan-Tagen (Gürtel nur am Beintag). Abgehakt wird je Tag:
/// Am nächsten Tag ist die Liste wieder offen. Gespeichert als JSON in `UserDefaults` (`storageKey`),
/// damit Views sie per `@AppStorage` beobachten können und kein Schema-Wechsel nötig ist.
public struct GymBag: Codable, Hashable, Sendable {
    public struct Item: Codable, Hashable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        /// Plan-Tage, an denen der Gegenstand gebraucht wird; leer = immer.
        public var planDayIDs: Set<UUID>

        public init(id: UUID = UUID(), name: String, planDayIDs: Set<UUID> = []) {
            self.id = id
            self.name = name
            self.planDayIDs = planDayIDs
        }

        public var isAlwaysNeeded: Bool {
            planDayIDs.isEmpty
        }
    }

    public static let storageKey = "workout.gymBag"
    /// Vorschläge für eine leere Liste.
    public static let suggestions = [
        String(localized: "Kopfhörer"),
        String(localized: "Handtuch"),
        String(localized: "Trinkflasche"),
        String(localized: "Gürtel"),
        String(localized: "Kreide"),
        String(localized: "Zughilfen"),
    ]

    public var items: [Item] = []
    /// Abgehakte Gegenstände am Tag `packedDay`.
    public var packedIDs: Set<UUID> = []
    /// Tag des Abhakens als „yyyy-MM-dd“; an einem anderen Tag gilt nichts als gepackt.
    public var packedDay: String?

    public init(items: [Item] = []) {
        self.items = items
    }

    /// Gegenstände für einen Plan-Tag; ohne Plan-Tag (freies Training) nur die, die immer gelten.
    public func items(for planDayID: UUID?) -> [Item] {
        items.filter { item in
            guard !item.isAlwaysNeeded else { return true }
            guard let planDayID else { return false }
            return item.planDayIDs.contains(planDayID)
        }
    }

    public func isPacked(_ item: Item, on date: Date, calendar: Calendar) -> Bool {
        packedDay == DayKey.make(date, calendar: calendar) && packedIDs.contains(item.id)
    }

    /// Hakt einen Gegenstand für heute ab bzw. wieder auf. Ein neuer Tag beginnt mit leerer Liste.
    public mutating func togglePacked(_ item: Item, on date: Date, calendar: Calendar) {
        let day = DayKey.make(date, calendar: calendar)
        if packedDay != day {
            packedDay = day
            packedIDs = []
        }
        if packedIDs.contains(item.id) {
            packedIDs.remove(item.id)
        } else {
            packedIDs.insert(item.id)
        }
    }

    /// Fügt einen Gegenstand hinzu; leere Namen und Dubletten werden ignoriert.
    public mutating func add(_ name: String, planDayIDs: Set<UUID> = []) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !items.contains(where: { $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        items.append(Item(name: trimmed, planDayIDs: planDayIDs))
    }

    public mutating func remove(_ item: Item) {
        items.removeAll { $0.id == item.id }
        packedIDs.remove(item.id)
    }

    /// Gegenstand an einem Plan-Tag brauchen bzw. nicht mehr; ohne Tage gilt er wieder immer.
    public mutating func toggle(_ planDayID: UUID, for item: Item) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        if items[index].planDayIDs.contains(planDayID) {
            items[index].planDayIDs.remove(planDayID)
        } else {
            items[index].planDayIDs.insert(planDayID)
        }
    }

    /// Gegenstand wieder für alle Trainings.
    public mutating func makeAlwaysNeeded(_ item: Item) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].planDayIDs = []
    }

    // MARK: Speichern

    public init(data: Data) {
        self = (try? JSONDecoder().decode(GymBag.self, from: data)) ?? GymBag()
    }

    public var data: Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }
}

/// Schlüssel eines Kalendertags, z. B. „2026-12-24“. Für Einstellungen, die je Tag gelten.
public enum DayKey {
    public static func make(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

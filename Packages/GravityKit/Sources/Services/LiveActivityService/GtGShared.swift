import Foundation
import WidgetKit

/// Stand des GtG-Tages (Grease the Groove), wie ihn Widget, Live Activity und Watch zeigen.
///
/// Die App schreibt ihn nach jeder Änderung in die App Group. Liegt hier und nicht in Domain, weil die
/// Widget-Extension nur dieses Modul einbindet.
public struct GtGDayState: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var exerciseName: String
    /// Tagesziel in Sätzen.
    public var target: Int
    public var repsPerSet: Int
    /// Tag, zu dem `setTimes` gehören (Tagesbeginn). An einem anderen Tag gilt 0.
    public var day: Date
    public var setTimes: [Date]
    public var totalReps: Int
    /// Geplante GtG-Zeiten des Tages (aus den Erinnerungen), z. B. 10, 13, 16 und 19 Uhr, für die Tageslinie.
    public var plannedTimes: [Date]

    public init(
        isEnabled: Bool,
        exerciseName: String,
        target: Int,
        repsPerSet: Int,
        day: Date,
        setTimes: [Date],
        totalReps: Int,
        plannedTimes: [Date] = []
    ) {
        self.isEnabled = isEnabled
        self.exerciseName = exerciseName
        self.target = max(1, target)
        self.repsPerSet = max(1, repsPerSet)
        self.day = day
        self.setTimes = setTimes.sorted()
        self.totalReps = totalReps
        self.plannedTimes = plannedTimes.sorted()
    }

    /// Platzhalter für Widget-Galerie und Vorschauen.
    public static let preview = GtGDayState(
        isEnabled: true,
        exerciseName: "Klimmzüge",
        target: 5,
        repsPerSet: 5,
        day: Calendar.current.startOfDay(for: .now),
        setTimes: [10, 13, 16].compactMap { Calendar.current.date(bySettingHour: $0, minute: 5, second: 0, of: .now) },
        totalReps: 15,
        plannedTimes: [10, 13, 16, 19].compactMap { Calendar.current.date(bySettingHour: $0, minute: 0, second: 0, of: .now) }
    )

    /// Stand zum Zeitpunkt `now`: Ist der Tag vorbei, beginnt der neue Tag bei 0, ohne dass die App laufen muss.
    public func current(at now: Date = .now, calendar: Calendar = .current) -> GtGDayState {
        guard !calendar.isDate(day, inSameDayAs: now) else { return self }
        let shift = calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: now)).day ?? 0
        return GtGDayState(
            isEnabled: isEnabled,
            exerciseName: exerciseName,
            target: target,
            repsPerSet: repsPerSet,
            day: calendar.startOfDay(for: now),
            setTimes: [],
            totalReps: 0,
            plannedTimes: plannedTimes.compactMap { calendar.date(byAdding: .day, value: shift, to: $0) }
        )
    }

    public var done: Int { setTimes.count }
    public var isComplete: Bool { done >= target }
    public var targetReps: Int { target * repsPerSet }
    public var fraction: Double { min(1, Double(done) / Double(target)) }

    /// Nächste geplante Zeit nach `now`, die noch keinen Satz hat.
    public func nextPlannedTime(after now: Date = .now) -> Date? {
        guard !isComplete else { return nil }
        return plannedTimes.first { $0 > now }
    }
}

/// Gemeinsamer GtG-Speicher von App, Widget und Live Activity in der App Group.
///
/// Neben dem Stand liegt eine Warteschlange für Tipps, die ausnahmsweise ohne laufende App ankommen
/// (z. B. wenn iOS den Intent in der Widget-Extension ausführt). Die App übernimmt sie beim nächsten Start.
public struct GtGSharedStore: Sendable {
    public static let widgetKinds = ["GravityGtGCounter", "GravityGtGRing", "GravityGtGDots", "GravityGtGTimeline"]
    static let stateKey = "gtg.dayState"
    static let pendingKey = "gtg.pending"
    public static let infoPlistKey = "GravityAppGroup"

    /// Ein Tipp, der noch nicht in der Datenbank steht.
    public struct PendingTap: Codable, Hashable, Sendable {
        public var date: Date
        /// +1 = Satz, −1 = letzten Satz zurücknehmen.
        public var delta: Int

        public init(date: Date, delta: Int) {
            self.date = date
            self.delta = delta
        }
    }

    private let groupID: String?

    public init(groupID: String? = Bundle.main.object(forInfoDictionaryKey: GtGSharedStore.infoPlistKey) as? String) {
        self.groupID = groupID?.isEmpty == false ? groupID : nil
    }

    private var defaults: UserDefaults? {
        guard let groupID, FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil else {
            return nil
        }
        return UserDefaults(suiteName: groupID)
    }

    public var isAvailable: Bool {
        defaults != nil
    }

    public func load() -> GtGDayState? {
        guard let data = defaults?.data(forKey: Self.stateKey) else { return nil }
        return try? JSONDecoder().decode(GtGDayState.self, from: data)
    }

    /// Speichert den Stand und zeichnet die GtG-Widgets neu, wenn er sich geändert hat.
    public func save(_ state: GtGDayState) {
        guard let defaults, state != load(), let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.stateKey)
        for kind in Self.widgetKinds {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
    }

    public func pendingTaps() -> [PendingTap] {
        guard let data = defaults?.data(forKey: Self.pendingKey) else { return [] }
        return (try? JSONDecoder().decode([PendingTap].self, from: data)) ?? []
    }

    public func appendPending(_ tap: PendingTap) {
        guard let defaults else { return }
        let all = pendingTaps() + [tap]
        defaults.set(try? JSONEncoder().encode(all), forKey: Self.pendingKey)
    }

    /// Gibt die wartenden Tipps zurück und leert die Warteschlange.
    public func takePending() -> [PendingTap] {
        let taps = pendingTaps()
        if !taps.isEmpty {
            defaults?.removeObject(forKey: Self.pendingKey)
        }
        return taps
    }

    /// Stand inklusive wartender Tipps, für die Anzeige im Widget.
    public func displayState(at now: Date = .now, calendar: Calendar = .current) -> GtGDayState? {
        guard var state = load()?.current(at: now, calendar: calendar) else { return nil }
        for tap in pendingTaps() where calendar.isDate(tap.date, inSameDayAs: now) {
            if tap.delta > 0 {
                state.setTimes.append(tap.date)
                state.totalReps += state.repsPerSet
            } else if !state.setTimes.isEmpty {
                state.setTimes.removeLast()
                state.totalReps = max(0, state.totalReps - state.repsPerSet)
            }
        }
        return state
    }
}

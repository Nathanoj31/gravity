import Foundation

/// Welche Bausteine des Wochenziels an welchem Tag erledigt sind (Tagesbeginn → Bausteine).
///
/// Ein Baustein zählt je Tag einmal: zwei Gym-Trainings am selben Tag sind ein Gym-Tag.
/// GtG steht nur an Tagen, an denen das Tagesziel erreicht ist; `homeDays` enthält dagegen jeden Tag
/// mit irgendeiner Zuhause- oder GtG-Einheit (für den Kalender).
public struct ActivityLog: Hashable, Sendable {
    public private(set) var days: [Date: Set<GoalActivity>]
    /// Tage mit Zuhause- oder GtG-Einheit, auch wenn das GtG-Tagesziel nicht erreicht ist.
    public private(set) var homeDays: Set<Date>

    public init(days: [Date: Set<GoalActivity>] = [:], homeDays: Set<Date> = []) {
        self.days = days
        self.homeDays = homeDays
    }

    public mutating func add(_ activity: GoalActivity, on date: Date, calendar: Calendar) {
        let day = calendar.startOfDay(for: date)
        days[day, default: []].insert(activity)
        if !activity.isGym { homeDays.insert(day) }
    }

    /// Merkt einen Zuhause-Tag nur für den Kalender, ohne ihn fürs Ziel zu zählen (z. B. GtG unter Tagesziel).
    public mutating func markHomeDay(_ date: Date, calendar: Calendar) {
        homeDays.insert(calendar.startOfDay(for: date))
    }

    public func activities(on date: Date, calendar: Calendar) -> Set<GoalActivity> {
        days[calendar.startOfDay(for: date)] ?? []
    }

    public func didGym(on date: Date, calendar: Calendar) -> Bool {
        activities(on: date, calendar: calendar).contains(.gym)
    }

    public func didHome(on date: Date, calendar: Calendar) -> Bool {
        homeDays.contains(calendar.startOfDay(for: date))
    }

    /// Gym-Tage, aufsteigend.
    public var gymDays: [Date] {
        days.filter { $0.value.contains(.gym) }.keys.sorted()
    }

    // MARK: - Speichern (Widget)

    /// Kompakte Form für die App Group: „yyyy-MM-dd“ → Schlüssel der Bausteine; Zuhause-Tage ohne Ziel als „home“.
    public func storage(calendar: Calendar) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for (day, activities) in days {
            result[Self.key(day, calendar: calendar)] = activities.map(\.key).sorted()
        }
        for day in homeDays where days[day]?.contains(where: { !$0.isGym }) != true {
            result[Self.key(day, calendar: calendar), default: []].append(Self.homeMarker)
        }
        return result
    }

    public init(storage: [String: [String]], calendar: Calendar) {
        self.init()
        for (key, values) in storage {
            guard let day = Self.date(key, calendar: calendar) else { continue }
            for value in values {
                if value == Self.homeMarker {
                    markHomeDay(day, calendar: calendar)
                } else if let activity = GoalActivity(key: value) {
                    add(activity, on: day, calendar: calendar)
                }
            }
        }
    }

    private static let homeMarker = "home"

    private static func key(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func date(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

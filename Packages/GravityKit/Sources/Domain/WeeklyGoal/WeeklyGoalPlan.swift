import Foundation

/// Zusammengesetztes Wochenziel als Wochenraster: an welchen Wochentagen welcher Baustein geplant ist,
/// z. B. Gym Mo/Mi/Fr, Samstagseinheit Sa, Handstand Mo–Fr = „3 Gym + Samstag + 5× Handstand“.
///
/// Die Tage sind ein Plan, keine Pflicht: Gezählt wird nur, **wie oft** ein Baustein in der Woche erledigt ist.
/// Das Ziel eines Bausteins ist die Zahl seiner geplanten Tage.
///
/// Regel für die Serie (Jonathans Wahl 6C): Eine Woche zählt, wenn das Gym-Ziel voll erreicht ist und die übrigen
/// Bausteine zusammen mindestens `homeShare` (Std. 80 %) schaffen. Wochen vor `homeRulesSince` zählen nur Gym,
/// damit eine bestehende Serie nicht rückwirkend reißt.
///
/// Gespeichert als JSON-Text in `UserDefaults` (`storageKey`), damit Views ihn per `@AppStorage` beobachten können.
public struct WeeklyGoalPlan: Hashable, Sendable, Codable {
    public static let storageKey = "analytics.weeklyGoalPlan"
    /// Wochentage 0 = Montag … 6 = Sonntag.
    public static let weekdays = 0..<7

    public struct Row: Hashable, Sendable, Codable, Identifiable {
        public var activity: GoalActivity
        public var weekdays: Set<Int>

        public init(activity: GoalActivity, weekdays: Set<Int>) {
            self.activity = activity
            self.weekdays = weekdays.filter(WeeklyGoalPlan.weekdays.contains)
        }

        public var id: String { activity.key }
        public var target: Int { weekdays.count }
    }

    public var rows: [Row]
    /// Anteil, den die Bausteine außer Gym zusammen schaffen müssen (0,5 … 1).
    public var homeShare: Double
    /// Ab dieser Woche zählen die Bausteine außer Gym für die Serie (Wochenbeginn).
    public var homeRulesSince: Date

    public init(rows: [Row], homeShare: Double = 0.8, homeRulesSince: Date) {
        self.rows = rows
        self.homeShare = min(max(homeShare, 0.5), 1)
        self.homeRulesSince = homeRulesSince
    }

    // MARK: - Ziele

    public func target(for activity: GoalActivity) -> Int {
        rows.first { $0.activity == activity }?.target ?? 0
    }

    public var gymTarget: Int { target(for: .gym) }

    /// Bausteine mit mindestens einem geplanten Tag, in Zeilenreihenfolge.
    public var activeRows: [Row] {
        rows.filter { $0.target > 0 }
    }

    public func isPlanned(_ activity: GoalActivity, weekday: Int) -> Bool {
        rows.first { $0.activity == activity }?.weekdays.contains(weekday) ?? false
    }

    /// Schaltet einen Tag eines Bausteins um; fehlende Bausteine werden angelegt.
    public mutating func toggle(_ activity: GoalActivity, weekday: Int) {
        guard Self.weekdays.contains(weekday) else { return }
        if let index = rows.firstIndex(where: { $0.activity == activity }) {
            if rows[index].weekdays.contains(weekday) {
                rows[index].weekdays.remove(weekday)
            } else {
                rows[index].weekdays.insert(weekday)
            }
        } else {
            rows.append(Row(activity: activity, weekdays: [weekday]))
        }
    }

    /// Kurzfassung, z. B. „3 Gym · Samstag · 5× Handstand“. Bausteine mit genau einem Tag ohne Zahl.
    public var summary: String {
        let parts = activeRows.map { row -> String in
            if row.activity.isGym { return String(localized: "\(row.target) Gym") }
            return row.target == 1 ? row.activity.name : String(localized: "\(row.target)× \(row.activity.name)")
        }
        return parts.isEmpty ? String(localized: "Kein Ziel") : parts.joined(separator: " · ")
    }

    /// Ändern sich die Ziele der Bausteine außer Gym, gelten die neuen Regeln erst ab dieser Woche.
    public mutating func applyChanges(from previous: WeeklyGoalPlan, now: Date, calendar: Calendar) {
        let homeTargets: (WeeklyGoalPlan) -> [String: Int] = { plan in
            Dictionary(plan.activeRows.filter { !$0.activity.isGym }.map { ($0.activity.key, $0.target) }) { first, _ in first }
        }
        if homeTargets(self) != homeTargets(previous) {
            homeRulesSince = max(previous.homeRulesSince, Self.weekStart(of: now, calendar: calendar))
        }
    }

    // MARK: - Standard und Speichern

    /// Kalender mit Wochenbeginn Montag, wie `Calendar.gravity` in den Auswertungen.
    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    static func weekStart(of date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// Standard: bisheriges Gym-Ziel verteilt auf die Woche, Samstagseinheit, Handstand Mo–Fr, GtG noch ohne Tage.
    public static func standard(gymTarget: Int, now: Date = .now, calendar: Calendar = WeeklyGoalPlan.calendar) -> WeeklyGoalPlan {
        WeeklyGoalPlan(
            rows: [
                Row(activity: .gym, weekdays: spread(gymTarget)),
                Row(activity: .routine(HomeRoutine.saturday.id), weekdays: [5]),
                Row(activity: .routine(HomeRoutine.handstand.id), weekdays: [0, 1, 2, 3, 4]),
                Row(activity: .gtg, weekdays: []),
            ],
            homeRulesSince: Self.weekStart(of: now, calendar: calendar)
        )
    }

    /// Verteilt `count` Tage gleichmäßig auf Mo–So, z. B. 3 → Mo, Mi, Fr.
    static func spread(_ count: Int) -> Set<Int> {
        let presets: [Int: Set<Int>] = [
            0: [], 1: [2], 2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 5: [0, 1, 2, 3, 4], 6: [0, 1, 2, 3, 4, 5],
        ]
        return presets[min(max(count, 0), 7)] ?? Set(weekdays)
    }

    /// Liest den gespeicherten Text; leer oder unlesbar ergibt den Standard aus dem alten Gym-Ziel.
    public init(storage: String, legacyGymTarget: Int = 3, now: Date = .now, calendar: Calendar = WeeklyGoalPlan.calendar) {
        if let data = storage.data(using: .utf8), let plan = try? JSONDecoder().decode(WeeklyGoalPlan.self, from: data) {
            self = plan
        } else {
            self = .standard(gymTarget: legacyGymTarget, now: now, calendar: calendar)
        }
    }

    public var storage: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    /// Schlüssel des alten, reinen Gym-Ziels; wird beim Speichern mitgeschrieben, damit ältere Stellen passen.
    public static let legacyGymTargetKey = "analytics.weeklyTarget"

    public static func load(from defaults: UserDefaults = .standard, now: Date = .now) -> WeeklyGoalPlan {
        let legacy = defaults.object(forKey: legacyGymTargetKey) as? Int ?? 3
        return WeeklyGoalPlan(storage: defaults.string(forKey: storageKey) ?? "", legacyGymTarget: legacy, now: now)
    }

    /// Legt beim ersten Start den Standard fest, damit `homeRulesSince` nicht mit jeder Woche wandert.
    public static func persistIfMissing(in defaults: UserDefaults = .standard, now: Date = .now) {
        guard defaults.string(forKey: storageKey) == nil else { return }
        load(from: defaults, now: now).save(to: defaults)
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(storage, forKey: Self.storageKey)
        defaults.set(max(gymTarget, 1), forKey: Self.legacyGymTargetKey)
    }
}

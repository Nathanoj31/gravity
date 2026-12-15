import Foundation

/// Was die Apple Watch ohne laufendes Training zeigt: Heute, Woche, Gym und letztes Training.
///
/// Das iPhone rechnet alles aus und schickt fertige Werte; die Watch zeigt sie nur an. Die Auslastung lädt die Watch
/// selbst live (`clubID`), damit sie auch Stunden nach dem letzten Abgleich noch stimmt.
public struct WatchDashboard: Codable, Equatable, Sendable {
    public var today: Today?
    public var week: Week
    public var gym: Gym
    public var lastWorkout: LastWorkout?
    /// Wann das iPhone den Stand gebaut hat.
    public var updatedAt: Date

    public init(today: Today?, week: Week, gym: Gym, lastWorkout: LastWorkout?, updatedAt: Date = .now) {
        self.today = today
        self.week = week
        self.gym = gym
        self.lastWorkout = lastWorkout
        self.updatedAt = updatedAt
    }

    // MARK: Heute

    /// Nächster Tag des Splits (`UpNextPlanDay`), wie die Home-Karte „Heute: Pull“.
    public struct Today: Codable, Equatable, Sendable {
        public var planName: String
        public var day: PlanDay
        /// Termin bei festen Wochentagen, wenn er nicht heute ist: Dann ist heute Ruhetag.
        public var scheduledDate: Date?
        /// Alle Tage des Plans zum Wechseln („Pull ⌄“).
        public var days: [PlanDay]
        /// Heute schon trainierter Tag, z. B. „Push“; gilt nur am Tag `doneDate`.
        public var doneName: String?
        public var doneDate: Date?

        public init(planName: String, day: PlanDay, scheduledDate: Date?, days: [PlanDay], doneName: String? = nil, doneDate: Date? = nil) {
            self.planName = planName
            self.day = day
            self.scheduledDate = scheduledDate
            self.days = days
            self.doneName = doneName
            self.doneDate = doneDate
        }

        /// Name des heute schon trainierten Tags, falls `now` noch derselbe Tag ist.
        public func doneToday(at now: Date, calendar: Calendar = .current) -> String? {
            guard let doneName, let doneDate, calendar.isDate(doneDate, inSameDayAs: now) else { return nil }
            return doneName
        }

        /// Ruhetag: Der nächste feste Tag liegt nach `now`.
        public func isRestDay(at now: Date, calendar: Calendar = .current) -> Bool {
            guard let scheduledDate else { return false }
            return calendar.startOfDay(for: scheduledDate) > calendar.startOfDay(for: now)
        }
    }

    public struct PlanDay: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var exercises: [Exercise]
        /// Geschätzte Dauer in Minuten.
        public var minutes: Int?
        /// Fester Wochentag, z. B. „Di“.
        public var weekday: String?

        public init(id: UUID, name: String, exercises: [Exercise], minutes: Int?, weekday: String? = nil) {
            self.id = id
            self.name = name
            self.exercises = exercises
            self.minutes = minutes
            self.weekday = weekday
        }
    }

    public struct Exercise: Codable, Equatable, Sendable {
        public var name: String
        /// Kurzfassung der Sätze, z. B. „4×6“ oder „3×8–10“.
        public var sets: String

        public init(name: String, sets: String) {
            self.name = name
            self.sets = sets
        }
    }

    // MARK: Woche

    /// Wochenziel (zusammengesetzt: Gym, Zuhause, GtG-Tage) und Serie.
    public struct Week: Codable, Equatable, Sendable {
        public var streakWeeks: Int
        public var parts: [Part]
        public var isReached: Bool
        /// Montag der Woche, zu der `parts` gehören.
        public var weekStart: Date

        public init(streakWeeks: Int, parts: [Part], isReached: Bool, weekStart: Date) {
            self.streakWeeks = max(streakWeeks, 0)
            self.parts = parts
            self.isReached = isReached
            self.weekStart = weekStart
        }

        public var done: Int { parts.reduce(0) { $0 + min($1.done, $1.target) } }
        public var target: Int { parts.reduce(0) { $0 + $1.target } }

        /// Stand zum Zeitpunkt `now`: In einer neuen Woche ist noch nichts erledigt.
        public func current(at now: Date, calendar: Calendar = .current) -> Week {
            guard let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start,
                  calendar.startOfDay(for: start) > calendar.startOfDay(for: weekStart) else { return self }
            let reset = parts.map { Part(key: $0.key, name: $0.name, done: 0, target: $0.target) }
            // Verpasste Woche: Ob die Serie riss, weiß erst das iPhone; bis dahin der letzte Stand.
            return Week(streakWeeks: streakWeeks, parts: reset, isReached: false, weekStart: start)
        }
    }

    public struct Part: Codable, Equatable, Sendable, Identifiable {
        /// `GoalActivity.key`, z. B. „gym“, „gtg“, „routine.handstand“.
        public var key: String
        public var name: String
        public var done: Int
        public var target: Int

        public init(key: String, name: String, done: Int, target: Int) {
            self.key = key
            self.name = name
            self.done = max(done, 0)
            self.target = max(target, 0)
        }

        public var id: String { key }
        public var isGym: Bool { key == "gym" }
        public var isGtG: Bool { key == "gtg" }
    }

    // MARK: Gym

    public struct Gym: Codable, Equatable, Sendable {
        public var showsOccupancy: Bool
        public var clubID: String
        /// Öffnungszeiten der nächsten Tage (Sondertage schon eingerechnet).
        public var hours: [DayHours]

        public init(showsOccupancy: Bool, clubID: String, hours: [DayHours]) {
            self.showsOccupancy = showsOccupancy
            self.clubID = clubID
            self.hours = hours
        }

        public func hours(on date: Date, calendar: Calendar = .current) -> DayHours? {
            hours.first { calendar.isDate($0.day, inSameDayAs: date) }
        }
    }

    /// Öffnungszeit eines Tages in Minuten nach Mitternacht, wie `GymOccupancyService.DayHours`:
    /// Schließen nach Mitternacht steht als Wert über 1440, `closes <= opens` heißt geschlossen.
    public struct DayHours: Codable, Equatable, Sendable {
        public var day: Date
        public var opens: Int
        public var closes: Int
        /// Abweichend von der normalen Woche, z. B. Heiligabend.
        public var isSpecial: Bool

        public init(day: Date, opens: Int, closes: Int, isSpecial: Bool = false) {
            self.day = day
            self.opens = opens
            self.closes = closes
            self.isSpecial = isSpecial
        }

        public var isClosed: Bool { closes <= opens }

        public static func clock(_ minutes: Int) -> String {
            let wrapped = minutes % 1_440
            return String(format: "%d:%02d", wrapped / 60, wrapped % 60)
        }

        public var opensText: String { Self.clock(opens) }
        public var closesText: String { Self.clock(closes) }
    }

    // MARK: Letztes Training

    public struct LastWorkout: Codable, Equatable, Sendable {
        public var title: String
        public var startedAt: Date
        public var minutes: Int
        public var score: Int?
        public var sets: Int
        /// Volumen in kg.
        public var volume: Double
        public var records: [Record]
        public var exercises: [Comparison]
        /// Datum der letzten gleichen Einheit, gegen die verglichen wird.
        public var comparedTo: Date?

        public init(
            title: String,
            startedAt: Date,
            minutes: Int,
            score: Int?,
            sets: Int,
            volume: Double,
            records: [Record],
            exercises: [Comparison],
            comparedTo: Date?
        ) {
            self.title = title
            self.startedAt = startedAt
            self.minutes = minutes
            self.score = score
            self.sets = sets
            self.volume = volume
            self.records = records
            self.exercises = exercises
            self.comparedTo = comparedTo
        }
    }

    public struct Record: Codable, Equatable, Sendable {
        public var exercise: String
        public var value: String

        public init(exercise: String, value: String) {
            self.exercise = exercise
            self.value = value
        }
    }

    public struct Comparison: Codable, Equatable, Sendable {
        public enum Trend: String, Codable, Sendable {
            case better, same, worse, new
        }

        public var exercise: String
        /// Bester Satz, z. B. „82,5×6“.
        public var best: String
        public var trend: Trend

        public init(exercise: String, best: String, trend: Trend) {
            self.exercise = exercise
            self.best = best
            self.trend = trend
        }
    }
}

enum WatchDashboardCoding {
    static let key = "dashboard"

    static func encode(_ dashboard: WatchDashboard) -> Data? {
        try? JSONEncoder().encode(dashboard)
    }

    static func dashboard(from message: [String: Any]) -> WatchDashboard? {
        guard let data = message[key] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchDashboard.self, from: data)
    }
}

public extension WatchDashboard {
    /// Gespeicherte Form für die Watch-Komplikationen (App Group).
    func encoded() -> Data? {
        WatchDashboardCoding.encode(self)
    }

    init?(data: Data) {
        guard let value = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        self = value
    }
}

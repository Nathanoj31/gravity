import Domain
import Foundation

/// Zusammenfassung eines Zeitraums (AN-06, AN-07, AN-09).
public struct PeriodStats: Hashable, Sendable {
    /// Einzelne Trainings (Einheiten). Mehrere am selben Tag zählen einzeln.
    public var workouts: Int
    /// Tage mit mindestens einem Training. Grundlage für Wochenziel und Serie.
    public var trainingDays: Int
    public var duration: TimeInterval
    public var volume: Double
    public var workingSets: Int
    public var setsPerMuscle: [MuscleGroup: Double]
    public var personalRecords: Int

    public init(_ digests: [WorkoutDigest], calendar: Calendar = .gravity) {
        workouts = digests.count
        trainingDays = Set(digests.map { calendar.startOfDay(for: $0.startedAt) }).count
        duration = digests.reduce(0) { $0 + $1.duration }
        volume = digests.reduce(0) { $0 + $1.volume }
        workingSets = digests.reduce(0) { $0 + $1.workingSets }
        personalRecords = digests.reduce(0) { $0 + $1.personalRecords }
        setsPerMuscle = digests.reduce(into: [:]) { result, digest in
            result.merge(digest.setsPerMuscle, uniquingKeysWith: +)
        }
    }

    public var averageDuration: TimeInterval {
        workouts > 0 ? duration / Double(workouts) : 0
    }
}

/// Zwei Zeiträume oder zwei Trainings nebeneinander (AN-09).
public struct Comparison: Hashable, Sendable {
    public var current: PeriodStats
    public var previous: PeriodStats

    public init(current: PeriodStats, previous: PeriodStats) {
        self.current = current
        self.previous = previous
    }

    public init(current: [WorkoutDigest], previous: [WorkoutDigest]) {
        self.init(current: PeriodStats(current), previous: PeriodStats(previous))
    }

    /// Relative Veränderung (0,1 = +10 %) oder `nil`, wenn es vorher nichts gab.
    public static func change(_ current: Double, from previous: Double) -> Double? {
        guard previous > 0 else { return nil }
        return (current - previous) / previous
    }

    public var volumeChange: Double? {
        Self.change(current.volume, from: previous.volume)
    }

    public var durationChange: Double? {
        Self.change(current.duration, from: previous.duration)
    }

    public var setsChange: Double? {
        Self.change(Double(current.workingSets), from: Double(previous.workingSets))
    }

    public var workoutDifference: Int {
        current.workouts - previous.workouts
    }
}

/// Wochenrückblick (AN-06): diese Woche im Vergleich zur Vorwoche.
public struct WeeklyReview: Hashable, Sendable {
    public var weekStart: Date
    public var comparison: Comparison

    public var stats: PeriodStats {
        comparison.current
    }

    /// - Parameter date: ein Tag der gewünschten Woche.
    public init(digests: [WorkoutDigest], weekContaining date: Date, calendar: Calendar = .gravity) {
        let start = calendar.startOfWeek(for: date)
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        let previousStart = calendar.date(byAdding: .day, value: -7, to: start) ?? start
        weekStart = start
        comparison = Comparison(
            current: digests.filter { $0.startedAt >= start && $0.startedAt < end },
            previous: digests.filter { $0.startedAt >= previousStart && $0.startedAt < start }
        )
    }
}

/// Trainingszeit-Statistik (AN-07): Verteilung über Wochentage und Tageszeiten.
public struct TrainingTimeDistribution: Hashable, Sendable {
    /// Anzahl Trainings je Wochentag, 1 = Montag … 7 = Sonntag.
    public var byWeekday: [Int: Int]
    /// Anzahl Trainings je Startstunde (0–23).
    public var byHour: [Int: Int]

    public init(digests: [WorkoutDigest], calendar: Calendar = .gravity) {
        var weekdays: [Int: Int] = [:]
        var hours: [Int: Int] = [:]
        for digest in digests {
            let weekday = calendar.component(.weekday, from: digest.startedAt)
            // Calendar: 1 = Sonntag; umrechnen auf 1 = Montag.
            weekdays[(weekday + 5) % 7 + 1, default: 0] += 1
            hours[calendar.component(.hour, from: digest.startedAt), default: 0] += 1
        }
        byWeekday = weekdays
        byHour = hours
    }

    /// Häufigste Startstunde, z. B. für Gravity Wrapped.
    public var favoriteHour: Int? {
        byHour.max { lhs, rhs in lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value }?.key
    }
}

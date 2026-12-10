import Domain
import Foundation

/// Wie gleichmäßig jemand schläft: Schwankung von Einschlaf- und Aufwachzeit (Standardabweichung).
public struct SleepRegularity: Hashable, Sendable {
    /// Einordnung der mittleren Schwankung.
    public enum Rating: Hashable, Sendable {
        /// Bis 30 Minuten.
        case regular
        /// Bis 60 Minuten.
        case moderate
        case irregular
    }

    /// Standardmäßig ausgewertete Nächte.
    public static let defaultNights = 14
    /// Darunter ist eine Schwankung nicht aussagekräftig.
    public static let minimumNights = 3

    public let nights: Int
    /// Schwankung der Einschlafzeit in Sekunden.
    public let bedtimeDeviation: TimeInterval
    /// Schwankung der Aufwachzeit in Sekunden.
    public let wakeDeviation: TimeInterval
    /// Mittlere Einschlafzeit in Sekunden seit 12 Uhr mittags (23:30 = 41.400).
    public let averageBedtime: TimeInterval
    /// Mittlere Aufwachzeit in Sekunden seit 12 Uhr mittags (7:00 = 68.400).
    public let averageWake: TimeInterval
    /// Mittlere Schlafdauer in Sekunden.
    public let averageAsleep: TimeInterval

    /// `nil` bei weniger als drei Nächten.
    public init?(_ nights: [SleepNight], calendar: Calendar = .current) {
        guard nights.count >= Self.minimumNights else { return nil }
        let bedtimes = nights.map { Self.secondsSinceNoon($0.start, calendar: calendar) }
        let wakes = nights.map { Self.secondsSinceNoon($0.end, calendar: calendar) }
        self.nights = nights.count
        bedtimeDeviation = Self.deviation(bedtimes)
        wakeDeviation = Self.deviation(wakes)
        averageBedtime = Self.mean(bedtimes)
        averageWake = Self.mean(wakes)
        averageAsleep = Self.mean(nights.map(\.asleep))
    }

    /// Die letzten `count` Nächte bis `now`; `nil` bei zu wenigen.
    public static func recent(
        _ nights: [SleepNight],
        count: Int = defaultNights,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> SleepRegularity? {
        let start = now.addingTimeInterval(-Double(count) * 86_400)
        return SleepRegularity(nights.filter { $0.end > start && $0.end <= now }, calendar: calendar)
    }

    /// Mittel aus beiden Schwankungen.
    public var averageDeviation: TimeInterval {
        (bedtimeDeviation + wakeDeviation) / 2
    }

    public var rating: Rating {
        switch averageDeviation {
        case ...(30 * 60): .regular
        case ...(60 * 60): .moderate
        default: .irregular
        }
    }

    /// Uhrzeit als Sekunden seit 12 Uhr mittags. So liegen 23:30 und 0:30 nebeneinander statt 23 Stunden auseinander.
    public static func secondsSinceNoon(_ date: Date, calendar: Calendar = .current) -> TimeInterval {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let seconds = Double((parts.hour ?? 0) * 3_600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0))
        return (seconds - 43_200 + 86_400).truncatingRemainder(dividingBy: 86_400)
    }

    private static func mean(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(max(values.count, 1))
    }

    private static func deviation(_ values: [Double]) -> Double {
        let average = mean(values)
        return (values.reduce(0) { $0 + ($1 - average) * ($1 - average) } / Double(max(values.count, 1))).squareRoot()
    }
}

/// Trainingsleistung nach gutem gegen kurzen Schlaf: Gym-Trainings, je nachdem wie lange die Nacht davor war.
public struct SleepPerformance: Hashable, Sendable {
    /// Durchschnittswerte einer Gruppe von Trainings.
    public struct Group: Hashable, Sendable {
        public var trainings = 0
        /// Ø Volumen je Training in kg.
        public var averageVolume: Double = 0
        /// Ø Arbeitssätze je Training.
        public var averageSets: Double = 0
        /// Ø Dauer je Training in Sekunden.
        public var averageDuration: TimeInterval = 0
    }

    /// Ab dieser Schlafdauer gilt eine Nacht als gut.
    public static let restedThreshold: TimeInterval = 7 * 3_600
    /// Mindestens so viele Trainings je Gruppe, sonst ist ein Vergleich nicht aussagekräftig.
    public static let minimumTrainings = 2

    /// Trainings nach mindestens 7 Stunden Schlaf.
    public let rested: Group
    /// Trainings nach weniger als 7 Stunden Schlaf.
    public let short: Group

    /// - Parameter digests: Trainings im Zeitraum; nur Gym-Trainings zählen.
    public init(nights: [SleepNight], digests: [WorkoutDigest], calendar: Calendar = .current) {
        var rested: [WorkoutDigest] = []
        var short: [WorkoutDigest] = []
        for digest in digests where digest.isGymSession {
            guard let night = Self.night(before: digest.startedAt, in: nights, calendar: calendar) else { continue }
            if night.asleep >= Self.restedThreshold {
                rested.append(digest)
            } else {
                short.append(digest)
            }
        }
        self.rested = Self.group(rested)
        self.short = Self.group(short)
    }

    public var hasEnoughData: Bool {
        rested.trainings >= Self.minimumTrainings && short.trainings >= Self.minimumTrainings
    }

    /// Die Nacht, nach der am selben Tag trainiert wurde.
    public static func night(before date: Date, in nights: [SleepNight], calendar: Calendar = .current) -> SleepNight? {
        nights.last { calendar.isDate($0.end, inSameDayAs: date) && $0.end <= date }
    }

    private static func group(_ digests: [WorkoutDigest]) -> Group {
        guard !digests.isEmpty else { return Group() }
        let count = Double(digests.count)
        return Group(
            trainings: digests.count,
            averageVolume: digests.reduce(0) { $0 + $1.volume } / count,
            averageSets: Double(digests.reduce(0) { $0 + $1.workingSets }) / count,
            averageDuration: digests.reduce(0) { $0 + $1.duration } / count
        )
    }
}

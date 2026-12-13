import Domain
import Foundation

/// Bereitschaft (AN-20, wie Whoop „Recovery“): ein Tageswert aus Schlaf, HRV, Ruhepuls und Trainingslast.
///
/// Jeder Faktor ergibt 0…1; fehlt einer (z. B. kein Schlaf in Health), zählen die übrigen anteilig.
/// - **Schlaf** der letzten Nacht: ab 8 h voll, unter 4 h null (Gewicht 30 %).
/// - **HRV** (SDNN der Apple Watch) heute gegen den Schnitt der 28 Tage davor: ab 5 % darüber voll,
///   ab 20 % darunter null (30 %).
/// - **Ruhepuls** heute gegen den Schnitt der 28 Tage davor: 2 Schläge darunter voll, 6 darüber null (20 %).
/// - **Trainingslast**: Arbeitssätze der letzten 7 Tage gegen den Wochenschnitt der 28 Tage davor.
///   Bis zum 1,1-Fachen voll, ab dem 1,6-Fachen nur noch 0,2 (20 %).
/// Richtwerte, keine medizinische Aussage.
public struct Readiness: Hashable, Sendable {
    public enum Factor: String, CaseIterable, Sendable {
        case sleep
        case heartRateVariability
        case restingHeartRate
        case load

        var weight: Double {
            switch self {
            case .sleep, .heartRateVariability: 0.3
            case .restingHeartRate, .load: 0.2
            }
        }
    }

    public enum Rating: Hashable, Sendable {
        case good
        case normal
        case low
    }

    /// Bewertung eines Faktors mit dem Wert für die Anzeige.
    public struct Part: Hashable, Sendable {
        public var factor: Factor
        /// 0…1
        public var score: Double
        /// Schlaf: Sekunden; HRV: Millisekunden; Ruhepuls: Schläge; Last: Verhältnis 7 Tage zu Wochenschnitt.
        public var value: Double
        /// Ruhepuls: Abweichung vom Schnitt in Schlägen; HRV: Abweichung als Anteil (0,1 = +10 %); sonst `nil`.
        public var change: Double?

        public var rating: Rating {
            score >= 0.75 ? .good : score >= 0.45 ? .normal : .low
        }
    }

    public var parts: [Part]

    /// 0…100
    public var score: Int {
        let weight = parts.reduce(0) { $0 + $1.factor.weight }
        guard weight > 0 else { return 0 }
        let value = parts.reduce(0) { $0 + $1.score * $1.factor.weight } / weight
        return Int((value * 100).rounded())
    }

    public var rating: Rating {
        score >= 75 ? .good : score >= 50 ? .normal : .low
    }

    public func part(_ factor: Factor) -> Part? {
        parts.first { $0.factor == factor }
    }

    /// `nil`, wenn kein einziger Faktor berechnet werden kann.
    public init?(
        sleep: [SleepNight],
        restingHeartRate: [HealthReading],
        heartRateVariability: [HealthReading] = [],
        trainings: [WorkoutDigest],
        now: Date,
        calendar: Calendar = .current
    ) {
        var parts: [Part] = []
        if let part = Self.sleepPart(sleep, now: now) { parts.append(part) }
        if let part = Self.variabilityPart(heartRateVariability, now: now, calendar: calendar) { parts.append(part) }
        if let part = Self.heartPart(restingHeartRate, now: now, calendar: calendar) { parts.append(part) }
        if let part = Self.loadPart(trainings, now: now) { parts.append(part) }
        guard !parts.isEmpty else { return nil }
        self.parts = parts
    }

    public init(parts: [Part]) {
        self.parts = parts
    }

    // MARK: Faktoren

    /// Letzte Nacht: endet höchstens 18 h vor jetzt.
    static func sleepPart(_ nights: [SleepNight], now: Date) -> Part? {
        guard let last = nights.max(by: { $0.end < $1.end }),
              last.end <= now, now.timeIntervalSince(last.end) < 18 * 3_600 else { return nil }
        let hours = last.asleep / 3_600
        return Part(factor: .sleep, score: clamp((hours - 4) / 4), value: last.asleep)
    }

    /// Ruhepuls von heute (oder gestern) gegen den Schnitt der 28 Tage davor; braucht mind. 5 Vergleichstage.
    static func heartPart(_ readings: [HealthReading], now: Date, calendar: Calendar) -> Part? {
        guard let values = latestAndBaseline(readings, now: now, calendar: calendar) else { return nil }
        let change = values.latest - values.average
        return Part(factor: .restingHeartRate, score: clamp((6 - change) / 8), value: values.latest, change: change)
    }

    /// HRV von heute (oder gestern) gegen den Schnitt der 28 Tage davor; höher ist besser erholt.
    static func variabilityPart(_ readings: [HealthReading], now: Date, calendar: Calendar) -> Part? {
        guard let values = latestAndBaseline(readings, now: now, calendar: calendar), values.average > 0 else { return nil }
        let change = values.latest / values.average - 1
        return Part(factor: .heartRateVariability, score: clamp((change + 0.2) / 0.25), value: values.latest, change: change)
    }

    /// Letzter Tageswert (heute oder gestern) und Schnitt der 28 Tage davor; braucht mind. 5 Vergleichstage.
    private static func latestAndBaseline(
        _ readings: [HealthReading],
        now: Date,
        calendar: Calendar
    ) -> (latest: Double, average: Double)? {
        let today = calendar.startOfDay(for: now)
        let recent = readings.filter { $0.date <= now }.sorted { $0.date < $1.date }
        guard let latest = recent.last, latest.date >= today.addingTimeInterval(-86_400) else { return nil }
        let baselineStart = calendar.startOfDay(for: latest.date).addingTimeInterval(-28 * 86_400)
        let baseline = recent.filter { $0.date >= baselineStart && $0.date < calendar.startOfDay(for: latest.date) }
        guard baseline.count >= 5 else { return nil }
        let average = baseline.reduce(0) { $0 + $1.value } / Double(baseline.count)
        return (latest.value, average)
    }

    /// Arbeitssätze der letzten 7 Tage gegen den Wochenschnitt der 28 Tage davor; braucht Trainings in beiden Zeiträumen.
    static func loadPart(_ trainings: [WorkoutDigest], now: Date) -> Part? {
        let weekStart = now.addingTimeInterval(-7 * 86_400)
        let baselineStart = weekStart.addingTimeInterval(-28 * 86_400)
        let acute = trainings.filter { $0.startedAt > weekStart && $0.startedAt <= now }.reduce(0) { $0 + $1.workingSets }
        let chronic = trainings.filter { $0.startedAt > baselineStart && $0.startedAt <= weekStart }.reduce(0) { $0 + $1.workingSets }
        guard chronic > 0 else { return nil }
        let ratio = Double(acute) / (Double(chronic) / 4)
        let score = ratio <= 1.1 ? 1 : max(0.2, 1 - (ratio - 1.1) / 0.5 * 0.8)
        return Part(factor: .load, score: score, value: ratio)
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

import Domain
import Foundation

/// Schätzt, wann ein Ziel erreicht ist, aus den besten Werten der letzten Trainings (AN-17).
///
/// Methode: robuste Trendgerade (Theil-Sen: Median aller paarweisen Steigungen) über die Werte der letzten
/// `windowDays` Tage. Ein einzelner Ausreißer (Supertag, Krankheit) verschiebt sie kaum. Die Prognose gilt
/// „bei gleichem Tempo“; Kraft wächst mit der Zeit langsamer, darum endet sie nach `horizonDays`.
public struct GoalForecaster: Sendable {
    /// Zeitraum, aus dem das Tempo stammt.
    public var windowDays: Int
    /// So viele Trainings braucht eine Schätzung mindestens.
    public var minimumSessions: Int
    /// Die Trainings müssen mindestens so viele Tage auseinanderliegen.
    public var minimumSpanDays: Int
    /// Weiter in die Zukunft wird nicht geschätzt.
    public var horizonDays: Int

    public init(windowDays: Int = 120, minimumSessions: Int = 3, minimumSpanDays: Int = 10, horizonDays: Int = 730) {
        self.windowDays = windowDays
        self.minimumSessions = minimumSessions
        self.minimumSpanDays = minimumSpanDays
        self.horizonDays = horizonDays
    }

    /// - Parameters:
    ///   - points: bester Wert je Training, beliebig sortiert.
    ///   - achievedAt: Tag, an dem das Ziel tatsächlich erfüllt wurde (z. B. 100 kg × 1 abgehakt).
    public func forecast(points: [GoalPoint], target: Double, achievedAt: Date?, now: Date) -> GoalForecast {
        if let achievedAt { return .reached(achievedAt) }
        let windowStart = now.addingTimeInterval(-Double(windowDays) * 86_400)
        let recent = points.filter { $0.date >= windowStart && $0.date <= now }.sorted { $0.date < $1.date }
        guard recent.count >= minimumSessions, let first = recent.first, let last = recent.last else {
            return .needsData(sessionsNeeded: max(minimumSessions - recent.count, 1))
        }
        guard last.date.timeIntervalSince(first.date) >= Double(minimumSpanDays) * 86_400 else {
            return .needsData(sessionsNeeded: 1)
        }

        let line = Self.theilSen(recent, origin: first.date)
        let weeklyGain = line.slopePerDay * 7
        // Weniger als 0,1 % des Ziels pro Woche gilt als Stillstand.
        guard weeklyGain > abs(target) * 0.001 else { return .stalled }

        let today = line.value(at: now, origin: first.date)
        // Liegt der Trend schon am Ziel, fehlt nur noch der eine Satz: dann in etwa einer Woche.
        let days = max((target - today) / line.slopePerDay, 7)
        guard days <= Double(horizonDays) else { return .beyondHorizon(weeklyGain: weeklyGain) }
        return .expected(now.addingTimeInterval(days * 86_400), weeklyGain: weeklyGain)
    }

    // MARK: Trendgerade

    struct Line {
        var intercept: Double
        var slopePerDay: Double

        func value(at date: Date, origin: Date) -> Double {
            intercept + slopePerDay * date.timeIntervalSince(origin) / 86_400
        }
    }

    static func theilSen(_ points: [GoalPoint], origin: Date) -> Line {
        let samples = points.map { (x: $0.date.timeIntervalSince(origin) / 86_400, y: $0.value) }
        var slopes: [Double] = []
        for (index, earlier) in samples.enumerated() {
            for later in samples.dropFirst(index + 1) where later.x - earlier.x > 0.5 {
                slopes.append((later.y - earlier.y) / (later.x - earlier.x))
            }
        }
        let slope = median(slopes) ?? 0
        let intercept = median(samples.map { $0.y - slope * $0.x }) ?? 0
        return Line(intercept: intercept, slopePerDay: slope)
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }
}

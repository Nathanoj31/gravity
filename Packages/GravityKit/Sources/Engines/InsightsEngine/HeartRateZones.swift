import Domain
import Foundation

/// Zeit in den fünf Pulszonen (Herz & Fitness).
///
/// Die Zonen sind Anteile der maximalen Herzfrequenz, wie bei Apple Fitness und den meisten Uhren:
/// Zone 1 ab 50 %, Zone 2 ab 60 %, Zone 3 ab 70 %, Zone 4 ab 80 %, Zone 5 ab 90 %.
/// Werte unter 50 % gelten als Pause und zählen in keine Zone.
public struct HeartRateZones: Sendable {
    /// Untere Grenzen der Zonen 1 bis 5 als Anteil der maximalen Herzfrequenz.
    public static let lowerBounds: [Double] = [0.5, 0.6, 0.7, 0.8, 0.9]
    /// Längste Lücke, die einem Pulswert zugerechnet wird. Größere Lücken (Uhr abgelegt) zählen nicht.
    public static let maximumGap: TimeInterval = 60

    public var maximumHeartRate: Double

    public init(maximumHeartRate: Double) {
        self.maximumHeartRate = max(maximumHeartRate, 100)
    }

    /// Maximale Herzfrequenz nach Tanaka (208 − 0,7 × Alter). Ohne Alter der höchste gemessene Wert,
    /// mindestens 180, damit wenige Messungen die Zonen nicht verzerren.
    public static func estimatedMaximum(age: Int?, observedMaximum: Double?) -> Double {
        if let age, age > 0 {
            return 208 - 0.7 * Double(age)
        }
        return max(observedMaximum ?? 0, 180)
    }

    /// Zone 1 bis 5 eines Pulswerts; `nil` unter 50 % der maximalen Herzfrequenz.
    public func zone(of heartRate: Double) -> Int? {
        let fraction = heartRate / maximumHeartRate
        guard let index = Self.lowerBounds.lastIndex(where: { fraction >= $0 }) else { return nil }
        return index + 1
    }

    /// Sekunden je Zone (Index 0 = Zone 1). Jeder Wert gilt bis zum nächsten, höchstens `maximumGap`.
    public func durations(_ samples: [HealthReading]) -> [TimeInterval] {
        var result = Array(repeating: TimeInterval(0), count: Self.lowerBounds.count)
        let sorted = samples.sorted { $0.date < $1.date }
        for (index, sample) in sorted.enumerated() {
            guard let zone = zone(of: sample.value) else { continue }
            let next = index + 1 < sorted.count ? sorted[index + 1].date : sample.date.addingTimeInterval(5)
            result[zone - 1] += min(next.timeIntervalSince(sample.date), Self.maximumGap)
        }
        return result
    }

    /// Zone mit der meisten Zeit (1 bis 5); `nil` ohne Zeit in einer Zone.
    public static func dominantZone(_ durations: [TimeInterval]) -> Int? {
        guard let maximum = durations.max(), maximum > 0, let index = durations.firstIndex(of: maximum) else { return nil }
        return index + 1
    }
}

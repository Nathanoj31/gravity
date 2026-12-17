import Domain
import Foundation

/// Ein Körperwert zu einem Zeitpunkt, z. B. ein Wiegen.
public struct DatedValue: Hashable, Sendable {
    public var date: Date
    public var value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

/// Gleitender Durchschnitt für das Körpergewicht (BO-01).
///
/// Jeder Punkt mittelt alle Werte der letzten `windowDays` Tage bis einschließlich seines Datums.
/// Das glättet Schwankungen durch Wasser und Mahlzeiten, ohne auf tägliches Wiegen angewiesen zu sein.
public struct BodyWeightTrend: Sendable {
    public var windowDays: Int

    public init(windowDays: Int = 7) {
        self.windowDays = max(windowDays, 1)
    }

    /// Messwerte nach Datum, älteste zuerst; doppelte Werte (gleicher Wert zur gleichen Zeit,
    /// z. B. aus zwei Apps in Apple Health) zählen nur einmal.
    public static func unique(_ values: [DatedValue]) -> [DatedValue] {
        MeasurementDuplicates.unique(values.sorted { $0.date < $1.date }, value: \.value, date: \.date)
    }

    /// Der zuletzt gemessene Wert, ungeglättet. Ihn zeigt die große Zahl (Gewicht „heute“).
    public static func latest(_ values: [DatedValue]) -> DatedValue? {
        values.max { $0.date < $1.date }
    }

    /// Geglättete Werte, ein Punkt je Messung, älteste zuerst.
    public func smoothed(_ values: [DatedValue]) -> [DatedValue] {
        let sorted = Self.unique(values)
        let window = TimeInterval(windowDays) * 86_400
        return sorted.map { point in
            let inWindow = sorted.filter { $0.date <= point.date && point.date.timeIntervalSince($0.date) < window }
            let average = inWindow.reduce(0) { $0 + $1.value } / Double(inWindow.count)
            return DatedValue(date: point.date, value: average)
        }
    }

    /// Veränderung der echten Messwerte über `days` Tage bis zur letzten Messung (ohne Glättung),
    /// z. B. 63,0 → 63,2 kg = +0,2 kg. Doppelte Werte zählen einmal. `nil` ohne älteren Wert.
    public static func measuredChange(_ values: [DatedValue], overDays days: Int) -> Double? {
        let measured = unique(values)
        guard let last = measured.last else { return nil }
        let start = last.date.addingTimeInterval(-TimeInterval(days) * 86_400)
        guard let reference = measured.last(where: { $0.date <= start }) ?? measured.first, reference.date < last.date else {
            return nil
        }
        return last.value - reference.value
    }

    /// Veränderung des geglätteten Werts über `days` Tage bis zum letzten Wert, z. B. „−0,4 kg in 30 Tagen“.
    /// `nil`, wenn es vor dem Zeitraum keinen Wert gibt.
    public func change(_ values: [DatedValue], overDays days: Int) -> Double? {
        let trend = smoothed(values)
        guard let last = trend.last else { return nil }
        let start = last.date.addingTimeInterval(-TimeInterval(days) * 86_400)
        guard let reference = trend.last(where: { $0.date <= start }) ?? trend.first, reference.date < last.date else {
            return nil
        }
        return last.value - reference.value
    }
}

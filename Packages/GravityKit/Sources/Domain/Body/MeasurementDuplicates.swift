import Foundation

/// Erkennt doppelte Messwerte, z. B. wenn eine Waage über zwei Apps in Apple Health schreibt.
///
/// Zwei Werte gelten als derselbe, wenn sie gleich groß sind und zur gleichen Zeit gemessen wurden
/// (kleine Abweichungen durch Rundung oder Umrechnung zählen nicht).
public enum MeasurementDuplicates {
    /// Größte Abweichung im Wert, die noch als „gleich“ gilt (z. B. 63,2 kg gegen 63,1999 kg aus Pfund).
    public static let valueTolerance = 0.005
    /// Größter Zeitabstand, der noch als „gleiche Zeit“ gilt.
    public static let timeTolerance: TimeInterval = 60

    public static func isSame(_ value: Double, at date: Date, as otherValue: Double, at otherDate: Date) -> Bool {
        abs(value - otherValue) <= valueTolerance && abs(date.timeIntervalSince(otherDate)) <= timeTolerance
    }

    /// Lässt von mehreren gleichen Werten nur den ersten stehen. Erwartet die Werte nach Datum sortiert (älteste zuerst).
    public static func unique<Item>(_ items: [Item], value: (Item) -> Double, date: (Item) -> Date) -> [Item] {
        var kept: [Item] = []
        kept.reserveCapacity(items.count)
        for item in items where !hasDuplicate(of: item, in: kept, value: value, date: date) {
            kept.append(item)
        }
        return kept
    }

    /// Sucht rückwärts nur in den Werten, die zeitlich nah genug liegen.
    private static func hasDuplicate<Item>(of item: Item, in kept: [Item], value: (Item) -> Double, date: (Item) -> Date) -> Bool {
        let itemValue = value(item)
        let itemDate = date(item)
        for candidate in kept.reversed() {
            let candidateDate = date(candidate)
            if itemDate.timeIntervalSince(candidateDate) > timeTolerance { return false }
            if isSame(itemValue, at: itemDate, as: value(candidate), at: candidateDate) { return true }
        }
        return false
    }
}

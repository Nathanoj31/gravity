import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import StrengthEngine

/// Eine Vollbild-Seite des Wochen-Rückblicks. Reihenfolge = Reihenfolge der Story.
enum WeekStoryPage: String, CaseIterable, Identifiable {
    case intro
    case days
    case volume
    case records
    case muscle
    case exercise
    case cardio
    case streak
    case summary

    var id: String { rawValue }

    var theme: StoryTheme {
        switch self {
        case .intro: .red
        case .days: .violet
        case .volume: .orange
        case .records: .yellow
        case .muscle: .pink
        case .exercise: .lime
        case .cardio: .blue
        case .streak: .teal
        case .summary: .night
        }
    }

    /// Seiten, für die es in der Woche genug Daten gibt.
    static func pages(for review: WeekInReview) -> [Self] {
        allCases.filter { page in
            switch page {
            case .volume: review.stats.volume > 0
            case .records: !review.records.isEmpty || review.heaviestLift != nil
            case .muscle: !review.topMuscles.isEmpty
            case .exercise: review.topExercise != nil
            case .cardio: review.cardioMeters >= 500
            case .streak: review.streakWeeks >= 2
            default: true
            }
        }
    }
}

/// Texte des Wochen-Rückblicks, getrennt von der Darstellung.
enum WeekStoryText {
    static let weekdayShort = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    /// „KW 49“
    static func weekTitle(_ review: WeekInReview) -> String {
        "KW \(review.weekNumber)"
    }

    /// „1.–7. Dez.“ bzw. „29. Dez. – 4. Jan.“
    static func dateRange(_ review: WeekInReview, calendar: Calendar = .gravity) -> String {
        let end = review.weekEnd(calendar: calendar)
        let locale = GravityFormat.locale
        let endText = end.formatted(.dateTime.day().month(.abbreviated).locale(locale))
        if calendar.isDate(review.weekStart, equalTo: end, toGranularity: .month) {
            return "\(review.weekStart.formatted(.dateTime.day().locale(locale)))–\(endText)"
        }
        return "\(review.weekStart.formatted(.dateTime.day().month(.abbreviated).locale(locale))) – \(endText)"
    }

    /// Satz zum Wochenziel, z. B. „Wochenziel geschafft: 3 von 3 Trainingstagen.“
    static func goal(_ review: WeekInReview) -> String {
        let days = review.stats.trainingDays
        let target = review.weeklyTarget
        if days > target {
            return "Ziel übertroffen: \(days) statt \(GravityFormat.count(target, "Trainingstag", "Trainingstagen"))."
        }
        if review.isGoalReached {
            return "Wochenziel geschafft: \(days) von \(GravityFormat.count(target, "Trainingstag", "Trainingstagen"))."
        }
        return "\(days) von \(GravityFormat.count(target, "Trainingstag", "Trainingstagen")) fürs Wochenziel."
    }

    /// Große Zahl mit Einheit, z. B. 12,4 Tonnen.
    struct Amount {
        let value: Double
        let fractionDigits: Int
        let unit: String
    }

    /// Volumen groß: ab einer Tonne in Tonnen, sonst in kg bzw. lbs.
    static func volumeNumber(_ kilograms: Double) -> Amount {
        let unit = GravityUnits.weight
        if unit == .kilograms, kilograms >= 1_000 {
            return Amount(value: kilograms / 1_000, fractionDigits: 1, unit: "Tonnen")
        }
        return Amount(value: (kilograms * unit.perKilogram).rounded(), fractionDigits: 0, unit: unit.symbol)
    }

    /// „+12 % zur Vorwoche“ oder „Erste Woche mit Volumen“.
    static func change(_ change: Double?, noun: String) -> String? {
        guard let change else { return nil }
        let percent = abs(change).formatted(.percent.precision(.fractionLength(0)).locale(GravityFormat.locale))
        if abs(change) < 0.005 { return "Genau so viel \(noun) wie letzte Woche." }
        return change > 0 ? "\(percent) mehr \(noun) als letzte Woche." : "\(percent) weniger \(noun) als letzte Woche."
    }

    /// Wichtigste Bestleistung als kurzer Text, z. B. „1RM“ oder „Meiste Wdh.“.
    static func recordKind(_ kind: PersonalRecordKind) -> String {
        switch kind {
        case .bestOneRepMax: "Neues 1RM"
        case .heaviestWeight: "Schwerstes Gewicht"
        case .mostReps: "Meiste Wdh."
        case .bestSetVolume: "Bester Satz"
        case .bestSessionVolume: "Meistes Volumen"
        case .longestHold: "Längstes Halten"
        }
    }

    /// Wert rechts in der Rekord-Zeile: bester Satz, sonst die Art der Bestleistung.
    static func recordValue(_ record: WeekInReview.Record) -> String {
        if let set = set(weight: record.weight, reps: record.reps) { return set }
        return record.kinds.first.map(recordKind) ?? ""
    }

    static func percent(_ share: Double) -> String {
        share.formatted(.percent.precision(.fractionLength(0)).locale(GravityFormat.locale))
    }

    /// „100 kg × 5“
    static func set(weight: Double?, reps: Int?) -> String? {
        guard let weight, let reps else { return nil }
        return "\(GravityFormat.weight(weight)) × \(reps)"
    }

    /// Abschlusssatz auf der letzten Seite.
    static func closing(_ review: WeekInReview) -> String {
        if review.stats.personalRecords > 0 {
            return "Starke Woche. Nächste Woche legen wir nach."
        }
        if review.isGoalReached {
            return "Ziel erreicht. Genau so geht’s weiter."
        }
        return "Jede Einheit zählt. Nächste Woche holst du den Rest."
    }
}

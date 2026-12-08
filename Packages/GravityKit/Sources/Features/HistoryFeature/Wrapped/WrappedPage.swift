import Analytics
import DesignSystem
import Foundation
import InsightsEngine

/// Eine Vollbild-Seite von Gravity Wrapped. Reihenfolge = Reihenfolge der Story.
enum WrappedPage: String, CaseIterable, Identifiable {
    case intro
    case workouts
    case time
    case volume
    case topExercises
    case muscles
    case strength
    case rhythm
    case streak
    case cardio
    case persona
    case summary

    var id: String { rawValue }

    var theme: WrappedTheme {
        switch self {
        case .intro: .red
        case .workouts: .violet
        case .time: .blue
        case .volume: .orange
        case .topExercises: .lime
        case .muscles: .pink
        case .strength: .yellow
        case .rhythm: .teal
        case .streak: .red
        case .cardio: .blue
        case .persona: .violet
        case .summary: .night
        }
    }

    /// Seiten, für die es im Jahr genug Daten gibt.
    static func pages(for review: YearInReview) -> [Self] {
        allCases.filter { page in
            switch page {
            case .volume: review.volume > 0
            case .topExercises: !review.topExercises.isEmpty
            case .muscles: !review.topMuscles.isEmpty
            case .strength: review.personalRecords > 0 || review.heaviestLift != nil
            case .rhythm: review.favoriteHour != nil
            case .streak: review.longestStreakWeeks >= 2
            case .cardio: review.cardioMeters >= 1_000
            default: true
            }
        }
    }
}

/// Texte und Vergleiche für Wrapped, getrennt von der Darstellung.
enum WrappedText {
    static let weekdayShort = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
    static let weekdayLong = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]

    static var monthShort: [String] { Calendar.gravity.veryShortStandaloneMonthSymbols }

    static func monthName(_ month: Int) -> String {
        let symbols = Calendar.gravity.standaloneMonthSymbols
        return symbols.indices.contains(month - 1) ? symbols[month - 1] : "–"
    }

    static func weekdayName(_ weekday: Int) -> String {
        weekdayLong.indices.contains(weekday - 1) ? weekdayLong[weekday - 1] : "–"
    }

    static func percent(_ value: Double, signed: Bool = false) -> String {
        let text = abs(value).formatted(.percent.precision(.fractionLength(0)).locale(GravityFormat.locale))
        guard signed else { return text }
        return (value >= 0 ? "+" : "−") + text
    }

    /// Trainingstage pro Woche im (bisherigen) Jahr.
    static func daysPerWeek(_ review: YearInReview, now: Date = .now, calendar: Calendar = .gravity) -> Double {
        let isCurrentYear = calendar.component(.year, from: now) == review.year
        let days = isCurrentYear ? Double(calendar.ordinality(of: .day, in: .year, for: now) ?? 365) : 365
        return Double(review.trainingDays) / max(days / 7, 1)
    }

    /// Anschaulicher Vergleich für das Gesamtvolumen, z. B. „12 Elefanten“.
    struct Comparison {
        let emoji: String
        let count: Double
        let name: String
    }

    private struct Thing {
        let emoji: String
        let weight: Double
        let singular: String
        let plural: String
    }

    static func volumeComparison(_ kilograms: Double) -> Comparison {
        let things = [
            Thing(emoji: "🐋", weight: 150_000, singular: "Blauwal", plural: "Blauwale"),
            Thing(emoji: "🐘", weight: 6_000, singular: "Elefant", plural: "Elefanten"),
            Thing(emoji: "🚗", weight: 1_500, singular: "Auto", plural: "Autos"),
            Thing(emoji: "🐻", weight: 400, singular: "Grizzly", plural: "Grizzlys"),
        ]
        let thing = things.first { kilograms / $0.weight >= 2 } ?? things[things.count - 1]
        let count = kilograms / thing.weight
        return Comparison(emoji: thing.emoji, count: count, name: count.rounded() == 1 ? thing.singular : thing.plural)
    }

    /// Vergleich für die Cardio-Strecke.
    static func distanceComparison(_ meters: Double) -> String {
        let marathons = meters / 42_195
        if marathons >= 1 {
            return "Das sind \(GravityFormat.number(marathons, maxFractionDigits: 1)) Marathons."
        }
        let laps = Int(meters / 400)
        return "Das sind \(GravityFormat.count(laps, "Runde", "Runden")) auf der Tartanbahn."
    }

    struct PersonaText {
        let emoji: String
        let title: String
        let message: String
    }

    static func persona(_ review: YearInReview) -> PersonaText {
        switch review.persona {
        case .recordHunter:
            PersonaText(emoji: "🏆", title: "Rekordjäger", message: "Bei fast jedem zweiten Training ein neuer Bestwert. Stillstand kennst du nicht.")
        case .metronome:
            PersonaText(
                emoji: "⏱️",
                title: "Das Uhrwerk",
                message: "\(review.longestStreakWeeks) Wochen am Stück im Ziel. Auf dich ist Verlass, egal was los ist."
            )
        case .legDayLover:
            PersonaText(emoji: "🦵", title: "Leg-Day-Liebhaber", message: "Bei dir wird der Beintag nicht geschwänzt. Er ist dein Lieblingstag.")
        case .upperBodyFan:
            PersonaText(
                emoji: "💪",
                title: "Oberkörper-Fan",
                message: "Brust, Rücken, Arme: hier passiert dein Training. Die Beine warten aufs nächste Jahr."
            )
        case .earlyBird:
            PersonaText(emoji: "🌅", title: "Frühaufsteher", message: "Während andere noch schlafen, hast du dein Training schon erledigt.")
        case .nightOwl:
            PersonaText(emoji: "🦉", title: "Nachteule", message: "Wenn das Gym leer wird, legst du erst richtig los.")
        case .allRounder:
            PersonaText(emoji: "🪐", title: "Allrounder", message: "Ausgewogen über Muskeln, Tage und Uhrzeiten. Gravity hält dich in der Umlaufbahn.")
        }
    }
}

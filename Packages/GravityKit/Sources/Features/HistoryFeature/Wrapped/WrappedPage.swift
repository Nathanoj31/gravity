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

    var theme: StoryTheme {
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

    /// Seiten, für die es im Zeitraum genug Daten gibt. Im Monats-Wrapped fehlt die Serie (höchstens 5 Wochen).
    static func pages(for review: YearInReview) -> [Self] {
        allCases.filter { page in
            switch page {
            case .streak where review.isMonth: false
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

    /// Trainingstage pro Woche im (bisherigen) Zeitraum.
    static func daysPerWeek(_ review: YearInReview) -> Double {
        Double(review.trainingDays) / max(Double(review.dayCount) / 7, 1)
    }

    /// „2026“ oder „November 2026“.
    static func periodTitle(_ review: YearInReview) -> String {
        guard let month = review.month else { return String(review.year) }
        return "\(monthName(month)) \(String(review.year))"
    }

    /// „des Jahres“ / „des Monats“.
    static func ofPeriod(_ review: YearInReview) -> String {
        review.isMonth ? "des Monats" : "des Jahres"
    }

    /// Vergleichszeitraum: „2025“ bzw. „im Oktober“.
    static func previousPeriod(_ review: YearInReview) -> String {
        guard let month = review.month else { return String(review.year - 1) }
        return "im \(monthName(month == 1 ? 12 : month - 1))"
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
                message: "Brust, Rücken, Arme: hier passiert dein Training. "
                    + "Die Beine warten auf \(review.isMonth ? "den nächsten Monat" : "das nächste Jahr")."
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

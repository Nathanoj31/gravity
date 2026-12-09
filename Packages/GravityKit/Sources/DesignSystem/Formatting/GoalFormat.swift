import Domain
import Foundation

/// Texte für Ziele mit Prognose (AN-17): Werte, Zielangabe und Prognose in Worten.
public enum GoalFormat {
    /// Wert in der Einheit des Ziels, z. B. `92,5 kg`, `+40 kg`, `12 Wdh.` oder `8 s`.
    public static func value(_ value: Double, metric: GoalMetric, kind: ExerciseKind?) -> String {
        switch metric {
        case .load:
            let rounded = (value * 10).rounded() / 10
            return (kind == .weightedBodyweight ? "+" : "") + GravityFormat.weight(rounded)
        case .reps:
            return "\(Int(value.rounded(.down))) " + String(localized: "Wdh.")
        case .hold:
            let seconds = value.rounded(.down)
            return seconds < 60 ? "\(Int(seconds)) s" : GravityFormat.clock(seconds)
        }
    }

    /// Zielangabe, z. B. `100 kg`, `100 kg × 5`, `20 Wdh.` oder `10 s`.
    public static func target(_ goal: TrainingGoal, kind: ExerciseKind?) -> String {
        let text = value(goal.target, metric: goal.metric, kind: kind)
        if case .load(let reps) = goal.metric, reps > 1 {
            return "\(text) × \(reps)"
        }
        return text
    }

    /// Ganze Zielbeschreibung, z. B. „100 kg Bankdrücken“ oder „Front Lever 10 s“.
    public static func title(_ goal: TrainingGoal, exerciseName: String? = nil, kind: ExerciseKind?) -> String {
        let name = exerciseName ?? goal.exerciseName
        switch goal.metric {
        case .load, .reps: return "\(target(goal, kind: kind)) \(name)"
        case .hold: return "\(name) \(target(goal, kind: kind))"
        }
    }

    /// Fortschritt pro Woche, z. B. `+1,2 kg pro Woche`.
    public static func weeklyGain(_ gain: Double, metric: GoalMetric) -> String {
        let unit: String
        switch metric {
        case .load: unit = GravityUnits.weight.symbol
        case .reps: unit = String(localized: "Wdh.")
        case .hold: unit = "s"
        }
        let shown = metric == .reps || metric == .hold ? gain : gain * GravityUnits.weight.perKilogram
        return String(localized: "+\(GravityFormat.number(shown, maxFractionDigits: 1)) \(unit) pro Woche")
    }

    /// Prognose als kurze Zeile, z. B. „Ca. Mitte März“ oder „Noch 2 Trainings bis zur ersten Prognose“.
    public static func forecast(_ forecast: GoalForecast, now: Date = .now, calendar: Calendar = .current) -> String {
        switch forecast {
        case .reached(let date):
            return String(localized: "Geschafft am \(date.formatted(.dateTime.day().month(.abbreviated).year().locale(GravityFormat.locale)))")
        case .expected(let date, _):
            return approximate(date, now: now, calendar: calendar)
        case .stalled:
            return String(localized: "Gerade kein Fortschritt, darum keine Prognose")
        case .beyondHorizon:
            return String(localized: "Bei diesem Tempo erst in über 2 Jahren")
        case .needsData(let needed):
            return String(localized: "Noch \(GravityFormat.count(needed, "Training", "Trainings")) bis zur ersten Prognose")
        }
    }

    /// Ungefährer Zeitpunkt: in den nächsten Wochen als Wochenzahl, danach als Monatsdrittel.
    /// Eine genaue Tagesangabe würde mehr Sicherheit vortäuschen, als die Schätzung hat.
    public static func approximate(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = max(calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0, 0)
        if days <= 10 { return String(localized: "In etwa einer Woche") }
        if days <= 56 {
            let weeks = Int((Double(days) / 7).rounded())
            return String(localized: "In ca. \(weeks) Wochen")
        }
        let day = calendar.component(.day, from: date)
        let part = day <= 10 ? String(localized: "Anfang") : (day <= 20 ? String(localized: "Mitte") : String(localized: "Ende"))
        let sameYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        let month = date.formatted(sameYear
            ? .dateTime.month(.wide).locale(GravityFormat.locale)
            : .dateTime.month(.wide).year().locale(GravityFormat.locale))
        return String(localized: "Ca. \(part) \(month)")
    }
}

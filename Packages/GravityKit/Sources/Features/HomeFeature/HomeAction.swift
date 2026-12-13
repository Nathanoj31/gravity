import Analytics
import Domain
import Foundation

/// Aktionen aus dem Home-Tab, die andere Bereiche betreffen.
/// Das Feature meldet nur die Absicht; der AppRouter entscheidet, wohin navigiert wird.
public enum HomeAction: Hashable, Sendable {
    case startFreeWorkout
    case logBodyWeight
    case startCardio
    case openPlans
    /// Übungs-Detailseite, z. B. aus der 1RM-Kachel (EX-09).
    case openExercise(UUID)
    /// Ein abgeschlossenes Training, z. B. aus der Session-Score-Kachel.
    case openWorkout(UUID)
    /// Körper-Tab mit Gewicht und Regeneration.
    case openBody
    /// Wochen-Rückblick als Story für die Woche dieses Tages.
    case openWeekStory(Date)
    /// Monats-Wrapped für einen Kalendermonat (AN-22).
    case openMonthWrapped(ReviewMonth)
    /// Fälligen Tag des Splits starten (Karte „Heute: Pull“, PL-02).
    case startPlanDay(UUID)
    /// Laufendes Training wieder öffnen.
    case resumeWorkout
    /// Ziele mit Prognose (AN-17).
    case openGoals
    /// GtG: einen Satz mit den eingestellten Wdh. zählen.
    case logGtGSet
    /// GtG: letzten Satz des Tages zurücknehmen.
    case undoGtGSet
    /// Sache einer Erinnerung starten, z. B. Max-Test aus der Tagesleiste „Dein Tag“.
    case startReminder(ReminderKind)
}

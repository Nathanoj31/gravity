import Foundation
import InsightsEngine

/// Texte zum Wochenziel, gemeinsam für Kopfbereich, Kachel und Kalender,
/// damit überall dieselben Begriffe und Zahlen stehen.
///
/// Das Wochenziel zählt **Trainingstage**. Einzelne Einheiten heißen **Trainings**.
enum WeeklyGoalText {
    /// „Trainingstag“ oder „Trainingstage“.
    static func days(_ count: Int) -> String {
        count == 1 ? String(localized: "Trainingstag") : String(localized: "Trainingstage")
    }

    /// Zahl mit Einheit, z. B. „1 Trainingstag“, „3 Trainingstage“.
    static func dayCount(_ count: Int) -> String {
        "\(count) \(days(count))"
    }

    /// Zahl mit Einheit, z. B. „1 Training“, „4 Trainings“.
    static func sessionCount(_ count: Int) -> String {
        count == 1 ? String(localized: "1 Training") : String(localized: "\(count) Trainings")
    }

    /// Einheit hinter der großen Zahl im Kopfbereich: „von 3 Trainingstagen“, bei übertroffenem Ziel nur „Trainingstage“.
    static func unit(_ progress: WeeklyGoalProgress) -> String {
        if progress.surplus > 0 { return days(progress.days) }
        return progress.target == 1
            ? String(localized: "von 1 Trainingstag")
            : String(localized: "von \(progress.target) Trainingstagen")
    }

    /// Kurzer Stand zum Ziel: „Noch 1 Tag bis zum Ziel“, „Wochenziel erreicht“, „1 Tag über dem Ziel“.
    static func status(_ progress: WeeklyGoalProgress) -> String {
        if progress.surplus > 0 {
            return progress.surplus == 1
                ? String(localized: "1 Tag über dem Ziel")
                : String(localized: "\(progress.surplus) Tage über dem Ziel")
        }
        if progress.isReached { return String(localized: "Wochenziel erreicht") }
        return progress.remaining == 1
            ? String(localized: "Noch 1 Tag bis zum Ziel")
            : String(localized: "Noch \(progress.remaining) Tage bis zum Ziel")
    }

    /// Zusatz, wenn an einem Tag mehrere Trainings waren: „4 Trainings an 3 Tagen“.
    static func sessionsDetail(_ progress: WeeklyGoalProgress) -> String? {
        guard progress.sessions > progress.days else { return nil }
        return String(localized: "\(sessionCount(progress.sessions)) an \(progress.days) Tagen")
    }
}

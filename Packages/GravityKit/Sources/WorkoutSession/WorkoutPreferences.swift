import Foundation

/// Schalter für den Ablauf eines Trainings, gespeichert in `UserDefaults`.
/// Die Einstellungen schreiben sie, das WorkoutFeature liest sie.
public enum WorkoutPreferences {
    /// Beim Start die Spindnummer im Vollbild abfragen (WO-02). Standard: an.
    public static let asksForLockerKey = "workout.asksForLocker"
    /// Display während des Live-Workouts nicht automatisch sperren. Standard: aus.
    public static let keepsScreenAwakeKey = "workout.keepsScreenAwake"
    /// Wie Satzwerte eingetragen werden (`SetInputMode`). Standard: Wischen.
    public static let setInputModeKey = "workout.setInputMode"
}

/// Eingabe der Satzwerte im Training (WO-04). Beide Wege lassen sich in den Einstellungen ausprobieren.
public enum SetInputMode: String, CaseIterable, Sendable {
    /// Wischen auf dem Wert ändert ihn Stufe für Stufe; ein Tipp öffnet Scroll-Rad und Tastatur.
    case swipe
    /// Ein Tipp öffnet den Ziffernblock für den ganzen Satz: Gewicht, Weiter, Wdh., Abhaken.
    case keypad

    public var title: String {
        switch self {
        case .swipe: String(localized: "Wischen")
        case .keypad: String(localized: "Ziffernblock")
        }
    }
}

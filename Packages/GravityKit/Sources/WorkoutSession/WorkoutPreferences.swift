import Foundation

/// Schalter für den Ablauf eines Trainings, gespeichert in `UserDefaults`.
/// Die Einstellungen schreiben sie, das WorkoutFeature liest sie.
public enum WorkoutPreferences {
    /// Beim Start die Spindnummer im Vollbild abfragen (WO-02). Standard: an.
    public static let asksForLockerKey = "workout.asksForLocker"
    /// Display während des Live-Workouts nicht automatisch sperren. Standard: aus.
    public static let keepsScreenAwakeKey = "workout.keepsScreenAwake"
    /// Vor der ersten Übung je Muskel 1–2 Aufwärmsätze anlegen (WO-15). Standard: an.
    public static let addsWarmupsKey = "workout.addsWarmups"

    /// Gespeicherter Wert von `addsWarmupsKey`, ohne Eintrag `true`.
    public static func addsWarmups(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: addsWarmupsKey) as? Bool ?? true
    }
}

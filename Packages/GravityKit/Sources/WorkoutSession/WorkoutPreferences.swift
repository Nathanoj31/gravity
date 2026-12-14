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

    /// Unter dem aktuellen Satz klein den Unterschied zum letzten Mal zeigen, z. B. „+2,5 kg“ (WO-31). Standard: an.
    public static let showsSetComparisonKey = "workout.showsSetComparison"

    /// Wie Satzwerte eingetragen werden (`SetInputMode`). Standard: Ziffernblock.
    public static let setInputModeKey = "workout.setInputMode"

    /// Nach Ende oder Überspringen der Pause das Eingabe-Blatt für den nächsten Satz öffnen (Variante 3A, 14.12.2026).
    /// Standard: an.
    public static let opensInputAfterRestKey = "workout.opensInputAfterRest"

    /// Aussehen des Eingabe-Blatts für einen Satz (`SetKeypadStyle`). Standard: Stufen.
    public static let keypadStyleKey = "workout.keypadStyle"
}

/// Aussehen des Eingabe-Blatts (WO-04, Variante 8B). Im Blatt und in den Einstellungen umschaltbar.
public enum SetKeypadStyle: String, CaseIterable, Sendable {
    /// Gewicht aus den Stufen des Geräts, Wdh. aus einem Zahlenraster: zwei Tipps pro Satz.
    case steps
    /// Klassischer Ziffernblock zum Eintippen.
    case digits

    public var title: String {
        switch self {
        case .steps: String(localized: "Stufen")
        case .digits: String(localized: "Ziffernblock")
        }
    }

    /// Die jeweils andere Darstellung, für den Umschalter im Blatt.
    public var toggled: Self {
        self == .steps ? .digits : .steps
    }
}

/// Eingabe der Satzwerte im Training (WO-24, WO-30).
public enum SetInputMode: String, CaseIterable, Sendable {
    /// Ein Tipp auf Gewicht oder Wdh. öffnet den Ziffernblock für den ganzen Satz.
    case keypad
    /// Unter dem aktuellen Satz stehen große Knöpfe („wie angezeigt“, „+1 Wdh.“, „+ Gewicht“), die den Satz
    /// mit einem Tipp eintragen und abhaken. Der Ziffernblock bleibt für Ausnahmen.
    case quickButtons

    public var title: String {
        switch self {
        case .keypad: String(localized: "Ziffernblock")
        case .quickButtons: String(localized: "Schnellknöpfe")
        }
    }
}

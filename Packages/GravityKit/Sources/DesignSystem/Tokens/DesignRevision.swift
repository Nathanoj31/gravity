import Foundation

/// Setzt nach einer Design-Runde einmalig die neuen Standardwerte, auch wenn vorher schon etwas
/// anderes ausgewählt war (die Testwerte der letzten Runde sollen nicht hängen bleiben).
/// Danach gilt wieder, was in den Einstellungen gewählt wird.
public enum DesignRevision {
    /// Aktuelle Runde: 4 (13.12.2026, Eckmarken, Sora, OLED-Schwarz).
    static let current = 4
    static let storageKey = "settings.designRevision"

    /// Einmal beim Start aufrufen, bevor die erste Ansicht gezeichnet wird.
    public static func applyDefaultsIfNeeded(_ defaults: UserDefaults = .standard) {
        guard defaults.integer(forKey: storageKey) < current else { return }
        defaults.set(SurfaceStyle.cornerMarks.rawValue, forKey: SurfaceStyle.storageKey)
        defaults.set(FontChoice.sora.rawValue, forKey: FontChoice.storageKey)
        defaults.set(BackdropTheme.oled.rawValue, forKey: BackdropTheme.storageKey)
        defaults.set(current, forKey: storageKey)
    }
}

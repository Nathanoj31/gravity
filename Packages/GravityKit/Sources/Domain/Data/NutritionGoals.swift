import Foundation

/// Tagesziele für Protein und Kalorien und die Grenze für die Protein-Erinnerung.
///
/// Die Werte stehen in `UserDefaults`, damit Home, Einstellungen und Erinnerungen dieselben lesen.
public enum NutritionGoals {
    public static let proteinGoalKey = "nutrition.proteinGoal"
    public static let energyGoalKey = "nutrition.energyGoal"

    /// Protein-Ziel in Gramm pro Tag.
    public static let defaultProteinGoal = 115
    /// Kalorien-Ziel in kcal pro Tag.
    public static let defaultEnergyGoal = 2_700
    /// Unter diesem Anteil des Protein-Ziels erinnert Gravity abends.
    public static let proteinReminderShare = 0.7

    public static func proteinGoal(_ defaults: UserDefaults = .standard) -> Double {
        let stored = defaults.integer(forKey: proteinGoalKey)
        return Double(stored > 0 ? stored : defaultProteinGoal)
    }

    public static func energyGoal(_ defaults: UserDefaults = .standard) -> Double {
        let stored = defaults.integer(forKey: energyGoalKey)
        return Double(stored > 0 ? stored : defaultEnergyGoal)
    }

    /// `true`, wenn heute weniger als 70 % des Protein-Ziels eingetragen sind.
    public static func isProteinBehind(_ grams: Double, goal: Double) -> Bool {
        grams < goal * proteinReminderShare
    }
}

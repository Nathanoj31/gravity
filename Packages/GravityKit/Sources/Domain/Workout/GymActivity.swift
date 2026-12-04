/// Was als Gym-Training zählt, z. B. für Kalender und Streak (AN-05).
///
/// Live geloggte und nachgetragene Trainings fanden im Gym statt. Aus Apple Health übernommene Trainings
/// zählen nur, wenn sie Krafttraining sind; Gehen, Laufen oder Radfahren draußen gehören nicht in den Gym-Kalender.
public enum GymActivity {
    /// Name, den der Health-Import für Kraft- und funktionelles Krafttraining vergibt.
    public static let strengthTraining = "Krafttraining"
    /// Name, den der Health-Import für Core-Training vergibt.
    public static let coreTraining = "Core-Training"

    /// Aktivitätsnamen importierter Trainings, die als Gym-Training gelten.
    public static let importedGymActivities: Set<String> = [strengthTraining, coreTraining]

    /// - Parameter title: bei importierten Trainings der deutsche Aktivitätsname aus Apple Health.
    public static func isGymSession(source: WorkoutSource, title: String?) -> Bool {
        switch source {
        case .live, .manual: true
        case .imported: title.map(importedGymActivities.contains) ?? false
        }
    }
}

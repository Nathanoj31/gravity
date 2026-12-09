import Domain
import Foundation

/// Alle Abzeichen von Gravity (AN-16).
///
/// Neue Abzeichen hier anhängen. IDs nie ändern oder wiederverwenden: Die Übersicht und die
/// Zusammenfassung erkennen Abzeichen an ihrer ID.
public enum MilestoneCatalog {
    public static let all: [MilestoneDefinition] = trainings + consistency + volume + records + skills

    /// Mindestdauer, damit ein Halten als „erstes Mal“ zählt.
    public static let firstHoldSeconds: Double = 3

    public static func definition(withID id: String) -> MilestoneDefinition? {
        all.first { $0.id == id }
    }

    // MARK: Trainings

    private static let trainings: [MilestoneDefinition] = [
        training(1, "Erstes Training", "figure.walk"),
        training(10, "10 Trainings", "10.circle"),
        training(25, "25 Trainings", "25.circle"),
        training(50, "50 Trainings", "50.circle"),
        training(100, "100. Training", "rosette"),
        training(200, "200 Trainings", "star.circle"),
        training(365, "365 Trainings", "sun.max.circle"),
        training(500, "500 Trainings", "sparkles"),
    ]

    private static func training(_ count: Int, _ title: String, _ symbol: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "trainings.\(count)",
            title: title,
            detail: count == 1 ? "Dein erstes Training abschließen" : "\(count) Trainings abschließen",
            systemImage: symbol,
            category: .trainings,
            metric: .trainings,
            threshold: Double(count)
        )
    }

    // MARK: Regelmäßigkeit

    private static let consistency: [MilestoneDefinition] = [
        streak(1, "Wochenziel geschafft", "checkmark.seal"),
        streak(4, "Ein Monat am Stück", "flame"),
        streak(8, "8 Wochen Serie", "flame"),
        streak(12, "Ein Quartal", "flame.fill"),
        streak(26, "Ein halbes Jahr", "flame.fill"),
        streak(52, "Ein ganzes Jahr", "crown"),
    ]

    private static func streak(_ weeks: Int, _ title: String, _ symbol: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "streak.\(weeks)",
            title: title,
            detail: weeks == 1 ? "Zum ersten Mal dein Wochenziel erreichen" : "\(weeks) Wochen in Folge dein Wochenziel erreichen",
            systemImage: symbol,
            category: .consistency,
            metric: .streakWeeks,
            threshold: Double(weeks)
        )
    }

    // MARK: Volumen

    private static let volume: [MilestoneDefinition] = [
        weekVolume(5, "scalemass"),
        weekVolume(10, "scalemass.fill"),
        weekVolume(20, "shippingbox.fill"),
        totalVolume(100, "mountain.2"),
        totalVolume(250, "mountain.2.fill"),
        totalVolume(500, "globe.europe.africa"),
        totalVolume(1_000, "moon.stars"),
    ]

    private static func weekVolume(_ tons: Int, _ symbol: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "volume.week.\(tons)",
            title: "\(tons) Tonnen in einer Woche",
            detail: "\(tons) t Volumen innerhalb einer Kalenderwoche",
            systemImage: symbol,
            category: .volume,
            metric: .weekVolume,
            threshold: Double(tons) * 1_000
        )
    }

    private static func totalVolume(_ tons: Int, _ symbol: String) -> MilestoneDefinition {
        let name = tons >= 1_000 ? "\(tons / 1_000).000" : "\(tons)"
        return MilestoneDefinition(
            id: "volume.total.\(tons)",
            title: "\(name) Tonnen bewegt",
            detail: "Insgesamt \(name) t Volumen über alle Trainings",
            systemImage: symbol,
            category: .volume,
            metric: .totalVolume,
            threshold: Double(tons) * 1_000
        )
    }

    // MARK: Bestleistungen

    private static let records: [MilestoneDefinition] = [
        record(1, "Erste Bestleistung", "trophy"),
        record(10, "10 Bestleistungen", "trophy"),
        record(25, "25 Bestleistungen", "trophy.fill"),
        record(50, "50 Bestleistungen", "trophy.fill"),
        record(100, "100 Bestleistungen", "medal"),
    ]

    private static func record(_ count: Int, _ title: String, _ symbol: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "records.\(count)",
            title: title,
            detail: count == 1 ? "Eine neue Bestleistung aufstellen" : "\(count) neue Bestleistungen aufstellen",
            systemImage: symbol,
            category: .records,
            metric: .records,
            threshold: Double(count)
        )
    }

    // MARK: Skills

    private static let skills: [MilestoneDefinition] = [
        stageCount(1, "Erste Skill-Stufe", "star"),
        stageCount(5, "5 Skill-Stufen", "star.leadinghalf.filled"),
        stageCount(10, "10 Skill-Stufen", "star.fill"),
        stageCount(20, "20 Skill-Stufen", "sparkles"),
        completedSkills(1, "Skill gemeistert", "crown"),
        completedSkills(3, "Drei Skills gemeistert", "crown.fill"),
        // Die erste saubere Wiederholung (bzw. 3 s Halten) der Stufe, für die man einen Skill kennt.
        // Stufen-IDs aus `SkillCatalog`; der Teil vor dem Punkt ist der Skill.
        firstRep("pullup.full", "Erster Klimmzug"),
        firstRep("pullup.oneArm", "Erster einarmiger Klimmzug"),
        firstRep("muscleup.full", "Erster Muscle-up"),
        firstRep("frontlever.full", "Erster Front Lever"),
        firstRep("backlever.full", "Erster Back Lever"),
        firstRep("pushup.oneArm", "Erster einarmiger Liegestütz"),
        firstRep("dips.rings", "Erster Ring-Dip"),
        firstRep("planche.full", "Erste Planche"),
        firstRep("handstand.free", "Erster freier Handstand"),
        firstRep("handstand.freePushup", "Erster freier Handstand-Liegestütz"),
        firstRep("lsit.full", "Erster L-Sit"),
        firstRep("dragonflag.full", "Erste Dragon Flag"),
        firstRep("pistol.full", "Erster Pistol Squat"),
        firstRep("nordic.full", "Erster Nordic Curl"),
    ]

    private static func stageCount(_ count: Int, _ title: String, _ symbol: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "skill.stages.\(count)",
            title: title,
            detail: count == 1 ? "Das Ziel einer Skill-Stufe erreichen" : "\(count) Skill-Stufen erreichen",
            systemImage: symbol,
            category: .skills,
            metric: .skillStages,
            threshold: Double(count)
        )
    }

    private static func completedSkills(_ count: Int, _ title: String, _ symbol: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "skill.complete.\(count)",
            title: title,
            detail: count == 1 ? "Alle Stufen eines Skills erreichen" : "Alle Stufen von \(count) Skills erreichen",
            systemImage: symbol,
            category: .skills,
            metric: .completedSkills,
            threshold: Double(count)
        )
    }

    private static func firstRep(_ stageID: String, _ title: String) -> MilestoneDefinition {
        MilestoneDefinition(
            id: "skill.first.\(stageID)",
            title: title,
            detail: "Eine saubere Wiederholung ohne Hilfe, bei Halte-Skills mindestens 3 s",
            systemImage: "figure.gymnastics",
            category: .skills,
            metric: .firstSkillRep(stageID: stageID),
            threshold: 1,
            skillID: stageID.split(separator: ".").first.map(String.init)
        )
    }
}

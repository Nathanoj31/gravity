import Domain
import Foundation

/// Woran ein Abzeichen gemessen wird.
public enum MilestoneMetric: Hashable, Sendable {
    /// Gezählte Trainings insgesamt.
    case trainings
    /// Längste Serie in Wochen mit erreichtem Wochenziel.
    case streakWeeks
    /// Volumen in kg innerhalb einer Kalenderwoche.
    case weekVolume
    /// Volumen in kg über alle Trainings.
    case totalVolume
    /// Neue Bestleistungen insgesamt.
    case records
    /// Erste saubere Wiederholung bzw. erstes Halten einer Skill-Stufe, z. B. der erste Muscle-up.
    case firstSkillRep(stageID: String)
    /// Erreichte Skill-Stufen über alle Skills.
    case skillStages
    /// Skills, deren Stufen alle erreicht sind.
    case completedSkills
}

/// Ein Abzeichen, wie es im Katalog steht (AN-16). Die `id` wird gespeichert und darf sich nie ändern.
public struct MilestoneDefinition: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    /// Was zu tun ist, z. B. „100 Trainings abschließen“.
    public let detail: String
    public let systemImage: String
    public let category: MilestoneCategory
    public let metric: MilestoneMetric
    /// Zielwert; bei `firstSkillRep` immer 1.
    public let threshold: Double
    /// Skill, zu dem das Abzeichen gehört (nur Kategorie `skills`). Ungestartete Skills blendet die Übersicht aus.
    public let skillID: String?

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        category: MilestoneCategory,
        metric: MilestoneMetric,
        threshold: Double,
        skillID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.category = category
        self.metric = metric
        self.threshold = threshold
        self.skillID = skillID
    }
}

/// Stand eines Abzeichens.
public struct Milestone: Identifiable, Hashable, Sendable {
    public let definition: MilestoneDefinition
    /// Wann das Ziel erreicht wurde; `nil`, solange es offen ist.
    public let achievedAt: Date?
    /// Aktueller Wert, z. B. 37 von 50 Trainings.
    public let current: Double

    public init(definition: MilestoneDefinition, achievedAt: Date?, current: Double) {
        self.definition = definition
        self.achievedAt = achievedAt
        self.current = current
    }

    public var id: String {
        definition.id
    }

    public var isAchieved: Bool {
        achievedAt != nil
    }

    /// Anteil am Ziel, 0…1.
    public var progress: Double {
        if isAchieved { return 1 }
        guard definition.threshold > 0 else { return 0 }
        return min(max(current / definition.threshold, 0), 1)
    }

    /// Erreicht innerhalb der letzten `days` Tage, für den dezenten „Neu“-Hinweis.
    public func isRecent(now: Date, days: Int = 7) -> Bool {
        guard let achievedAt else { return false }
        return achievedAt <= now && now.timeIntervalSince(achievedAt) < Double(days) * 86_400
    }
}

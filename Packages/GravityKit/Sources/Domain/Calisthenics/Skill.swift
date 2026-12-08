/// Bereich eines Calisthenics-Skills, für die Gruppierung im Skill-Baum (CA-05).
public enum SkillCategory: String, CaseIterable, Codable, Sendable {
    case pull
    case push
    case core
    case legs

    public var displayName: String {
        switch self {
        case .pull: "Ziehen"
        case .push: "Drücken"
        case .core: "Rumpf"
        case .legs: "Beine"
        }
    }
}

/// Ziel einer Skill-Stufe, z. B. „3 × 15 s“ oder „3 × 8 Wdh.“ (CA-01).
public struct SkillGoal: Hashable, Codable, Sendable {
    public enum Metric: Hashable, Codable, Sendable {
        case reps(Int)
        case hold(seconds: Double)
    }

    public let metric: Metric
    /// So viele Sätze müssen in einem Training das Ziel erreichen.
    public let sets: Int

    public init(_ metric: Metric, sets: Int = 3) {
        self.metric = metric
        self.sets = sets
    }

    public static func reps(_ reps: Int, sets: Int = 3) -> Self {
        Self(.reps(reps), sets: sets)
    }

    public static func hold(_ seconds: Double, sets: Int = 3) -> Self {
        Self(.hold(seconds: seconds), sets: sets)
    }

    /// Zielwert eines Satzes: Wdh. oder Sekunden.
    public var target: Double {
        switch metric {
        case .reps(let reps): Double(reps)
        case .hold(let seconds): seconds
        }
    }

    /// Erreichter Wert eines Satzes, passend zur Kennzahl.
    public func value(of values: SetValues) -> Double? {
        switch metric {
        case .reps: values.reps.map(Double.init)
        case .hold: values.durationSeconds
        }
    }
}

/// Eine Stufe eines Skills, z. B. „Tuck Planche“. Jede Stufe ist eine eigene Übung.
public struct SkillStage: Identifiable, Hashable, Sendable {
    /// Stabil gespeichert an der Übung (`Exercise.skillStageRaw`), z. B. `planche.tuck`.
    public let id: String
    public let goal: SkillGoal
    /// Übung, die beim Katalog-Abgleich angelegt bzw. verknüpft wird.
    public let exercise: ExerciseDraft

    public init(id: String, goal: SkillGoal, exercise: ExerciseDraft) {
        self.id = id
        self.goal = goal
        self.exercise = exercise
    }

    public var name: String {
        exercise.trimmedName
    }
}

/// Ein Skill mit aufeinander aufbauenden Stufen, z. B. Planche: Lean → Tuck → Advanced Tuck → Straddle → Full (CA-01).
public struct Skill: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let category: SkillCategory
    public let stages: [SkillStage]

    public init(id: String, name: String, category: SkillCategory, stages: [SkillStage]) {
        self.id = id
        self.name = name
        self.category = category
        self.stages = stages
    }
}

import Foundation

/// Was ein Ziel misst (AN-17).
public enum GoalMetric: Hashable, Codable, Sendable {
    /// Gewicht für mindestens `reps` Wdh., z. B. „100 kg Bankdrücken“ (`reps: 1`).
    /// Bei Übungen mit Zusatzgewicht zählt das Zusatzgewicht, z. B. „Dips +40 kg“.
    case load(reps: Int)
    /// Wdh. in einem Satz, z. B. „20 Klimmzüge“.
    case reps
    /// Haltezeit in Sekunden, z. B. „Front Lever 10 s“.
    case hold

    /// Welche Ziele zur Übungsart passen; die erste Art ist die übliche.
    public static func options(for kind: ExerciseKind) -> [GoalMetric] {
        switch kind {
        case .weightReps: [.load(reps: 1)]
        case .weightedBodyweight: [.load(reps: 1), .reps]
        case .bodyweight, .assistedBodyweight: [.reps]
        case .duration: [.hold]
        case .cardio: []
        }
    }

    /// Gleiche Art unabhängig von der Wdh.-Zahl, z. B. für Auswahllisten.
    public var family: Family {
        switch self {
        case .load: .load
        case .reps: .reps
        case .hold: .hold
        }
    }

    public enum Family: String, Hashable, Sendable, CaseIterable {
        case load
        case reps
        case hold
    }
}

/// Ein persönliches Ziel zu einer Übung, z. B. „100 kg Bank“ oder „Front Lever 10 s“ (AN-17).
///
/// Ziele liegen bewusst nicht in der Datenbank, sondern als JSON in den Einstellungen (`TrainingGoals`):
/// so braucht es keine neue Schema-Version, und das Backup nimmt sie trotzdem mit.
public struct TrainingGoal: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var exerciseID: UUID
    /// Name der Übung beim Anlegen, falls die Übung später fehlt.
    public var exerciseName: String
    public var metric: GoalMetric
    /// Zielwert: kg (Gewicht bzw. Zusatzgewicht), Wdh. oder Sekunden.
    public var target: Double
    public var createdAt: Date
    /// Wann das Ziel erreicht wurde; erreichte Ziele wandern in „Geschafft“.
    public var achievedAt: Date?

    public init(
        id: UUID = UUID(),
        exerciseID: UUID,
        exerciseName: String,
        metric: GoalMetric,
        target: Double,
        createdAt: Date = .now,
        achievedAt: Date? = nil
    ) {
        self.id = id
        self.exerciseID = exerciseID
        self.exerciseName = exerciseName
        self.metric = metric
        self.target = target
        self.createdAt = createdAt
        self.achievedAt = achievedAt
    }

    public var isAchieved: Bool {
        achievedAt != nil
    }
}

/// Alle Ziele, als JSON-Text für `@AppStorage(TrainingGoals.storageKey)`.
public struct TrainingGoals: Hashable, Sendable, RawRepresentable {
    public static let storageKey = "goals.items"

    public var items: [TrainingGoal]

    public init(_ items: [TrainingGoal] = []) {
        self.items = items
    }

    public init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let items = try? JSONDecoder.goals.decode([TrainingGoal].self, from: data) else {
            return nil
        }
        self.items = items
    }

    public var rawValue: String {
        guard let data = try? JSONEncoder.goals.encode(items), let text = String(bytes: data, encoding: .utf8) else { return "[]" }
        return text
    }

    /// Offene Ziele, älteste zuerst.
    public var open: [TrainingGoal] {
        items.filter { !$0.isAchieved }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Erreichte Ziele, neueste zuerst.
    public var achieved: [TrainingGoal] {
        items.filter(\.isAchieved).sorted { ($0.achievedAt ?? .distantPast) > ($1.achievedAt ?? .distantPast) }
    }

    public func goals(for exerciseID: UUID) -> [TrainingGoal] {
        items.filter { $0.exerciseID == exerciseID }
    }

    /// Legt ein Ziel an oder ersetzt eines mit derselben ID.
    public mutating func save(_ goal: TrainingGoal) {
        if let index = items.firstIndex(where: { $0.id == goal.id }) {
            items[index] = goal
        } else {
            items.append(goal)
        }
    }

    public mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    /// Hält fest, wann ein Ziel erreicht wurde. Gibt zurück, ob sich etwas geändert hat.
    @discardableResult
    public mutating func markAchieved(_ id: UUID, at date: Date) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].achievedAt == nil else { return false }
        items[index].achievedAt = date
        return true
    }
}

private extension JSONEncoder {
    static var goals: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        return encoder
    }
}

private extension JSONDecoder {
    static var goals: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}

// MARK: - Fortschritt und Prognose

/// Bester Wert eines Trainings für ein Ziel.
public struct GoalPoint: Hashable, Sendable {
    public var date: Date
    public var value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

/// Wann ein Ziel voraussichtlich erreicht ist (AN-17).
public enum GoalForecast: Hashable, Sendable {
    /// Schon geschafft, am angegebenen Tag.
    case reached(Date)
    /// Bei gleichem Tempo voraussichtlich an diesem Tag; `weeklyGain` in der Einheit des Ziels pro Woche.
    case expected(Date, weeklyGain: Double)
    /// Kein Fortschritt in den letzten Wochen: keine seriöse Schätzung möglich.
    case stalled
    /// Bei gleichem Tempo erst in über zwei Jahren.
    case beyondHorizon(weeklyGain: Double)
    /// Zu wenige Trainings mit dieser Übung; `sessionsNeeded` fehlen noch.
    case needsData(sessionsNeeded: Int)
}

/// Stand eines Ziels: Verlauf, Bestwert und Prognose.
public struct GoalProgress: Hashable, Sendable {
    public var goal: TrainingGoal
    /// Bester Wert je Training, älteste zuerst.
    public var points: [GoalPoint]
    /// Bester Wert bisher (bei Gewichtszielen auf die Ziel-Wdh. umgerechnet).
    public var best: Double?
    public var forecast: GoalForecast

    public init(goal: TrainingGoal, points: [GoalPoint], best: Double?, forecast: GoalForecast) {
        self.goal = goal
        self.points = points
        self.best = best
        self.forecast = forecast
    }

    /// Anteil vom Ziel (0…1), z. B. 0,9 bei 90 von 100 kg.
    public var fraction: Double {
        guard goal.target > 0, let best else { return 0 }
        if case .reached = forecast { return 1 }
        return min(max(best / goal.target, 0), 1)
    }

    /// Was zum Ziel noch fehlt; `nil`, wenn es erreicht ist oder noch kein Wert vorliegt.
    public var remaining: Double? {
        if case .reached = forecast { return nil }
        guard let best else { return nil }
        return max(goal.target - best, 0)
    }
}

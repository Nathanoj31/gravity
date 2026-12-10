import Domain
import Foundation
import InsightsEngine
import Persistence
import ProgressionEngine
import StrengthEngine

/// Skill-Fortschritt aus den Übungen der Datenbank (CA-01, CA-05).
///
/// Übungen gehören über `Exercise.skillStageRaw` zu einer Stufe. Mehrere Übungen derselben Stufe
/// (z. B. eine eigene „Klimmzüge eng“) zählen zusammen.
@MainActor
public struct SkillReport {
    public let skills: [SkillProgress]
    /// Übung je Stufen-ID, für die Navigation und den Max-Test.
    public let exerciseIDs: [String: UUID]

    public init(exercises: [Exercise]) {
        var sessions: [String: [ExerciseSession]] = [:]
        var ids: [String: UUID] = [:]
        for exercise in exercises {
            guard let stage = exercise.skillStageRaw else { continue }
            sessions[stage, default: []] += ExerciseHistory(exercise: exercise).sessions
            // Die mitgelieferte Übung hat Vorrang, falls mehrere auf dieselbe Stufe zeigen.
            if ids[stage] == nil || exercise.isBuiltIn {
                ids[stage] = exercise.id
            }
        }
        skills = SkillCatalog.all.map { SkillEvaluator.evaluate($0, sessions: sessions) }
        exerciseIDs = ids
    }

    /// Fortschritt eines Skills.
    public func progress(of skillID: String) -> SkillProgress? {
        skills.first { $0.skill.id == skillID }
    }

    /// Übungen für einen Max-Test (CA-09): Klimmzüge, Dips und Liegestütze als Grundlage, dazu die aktuelle
    /// Stufe jedes begonnenen Halte-Skills (z. B. Tuck Front Lever).
    public var maxTestStageIDs: [String] {
        let basics = ["pullup.full", "dips.full", "pushup.full"]
        let holds = skills.compactMap { progress -> String? in
            guard progress.isStarted else { return nil }
            let index = progress.currentIndex ?? progress.stages.count - 1
            let stage = progress.stages[index].stage
            guard case .hold = stage.goal.metric else { return nil }
            return stage.id
        }
        return (basics + holds).filter { exerciseIDs[$0] != nil }
    }
}

/// Ergebnisse der Max-Tests je Übung (CA-09): Sätze vom Typ „Max-Test“, bester Wert je Training.
@MainActor
public struct MaxTestReport {
    public struct Entry: Identifiable, Sendable {
        public let exerciseID: UUID
        public let name: String
        public let kind: ExerciseKind
        /// Wdh. bzw. Sekunden je Test, älteste zuerst.
        public let results: [DatedValue]

        public var id: UUID {
            exerciseID
        }

        public var latest: DatedValue? {
            results.last
        }

        public var best: Double? {
            results.map(\.value).max()
        }

        /// Veränderung des letzten Tests gegenüber dem davor.
        public var change: Double? {
            guard results.count >= 2 else { return nil }
            return results[results.count - 1].value - results[results.count - 2].value
        }
    }

    public let entries: [Entry]

    public init(exercises: [Exercise]) {
        entries = exercises.compactMap { exercise in
            let results = (exercise.workoutExercises ?? []).compactMap { entry -> DatedValue? in
                guard let workout = entry.workout, workout.endedAt != nil else { return nil }
                let values = (entry.sets ?? [])
                    .filter { $0.type == .maxTest && $0.isCompleted && $0.participant == .user }
                    .compactMap { exercise.kind == .duration ? $0.durationSeconds : $0.reps.map(Double.init) }
                guard let best = values.max() else { return nil }
                return DatedValue(date: workout.startedAt, value: best)
            }
            guard !results.isEmpty else { return nil }
            return Entry(exerciseID: exercise.id, name: exercise.name, kind: exercise.kind, results: results.sorted { $0.date < $1.date })
        }
        .sorted { ($0.latest?.date ?? .distantPast) > ($1.latest?.date ?? .distantPast) }
    }

    /// Datum des letzten Max-Tests.
    public var lastTestDate: Date? {
        entries.compactMap(\.latest?.date).max()
    }

    /// Wann der nächste Test fällig ist; `nil` ohne bisherigen Test oder bei ausgeschalteter Erinnerung.
    public func nextDue(intervalWeeks: Int, calendar: Calendar = .current) -> Date? {
        guard intervalWeeks > 0, let lastTestDate else { return nil }
        return calendar.date(byAdding: .weekOfYear, value: intervalWeeks, to: calendar.startOfDay(for: lastTestDate))
    }
}

/// Einstellung der Max-Test-Erinnerung (CA-09), gemeinsam für Skill-Ansicht und App.
public enum MaxTestReminder {
    /// Wochen zwischen zwei Tests; 0 = aus. Standard: alle 5 Wochen (Jonathan, 10.12.2026).
    /// Uhrzeit und An/Aus der Mitteilung stehen in Einstellungen → Erinnerungen (`ReminderKind.maxTest`).
    public static let intervalKey = "maxTest.intervalWeeks"
    public static let defaultIntervalWeeks = 5
    public static let options = [0, 4, 5, 6, 8, 12]

    public static var intervalWeeks: Int {
        UserDefaults.standard.object(forKey: intervalKey) as? Int ?? defaultIntervalWeeks
    }
}

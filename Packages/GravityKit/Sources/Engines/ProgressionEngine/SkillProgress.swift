import Domain
import Foundation
import StrengthEngine

/// Stand einer Skill-Stufe (CA-01).
public enum SkillStageState: Hashable, Sendable {
    /// Ziel erreicht, selbst oder über eine spätere Stufe (dann mit deren Datum). `nil` nur ohne Datum.
    case achieved(Date?)
    /// Die Stufe, an der gerade gearbeitet wird.
    case current
    case locked

    public var isAchieved: Bool {
        if case .achieved = self { return true }
        return false
    }
}

/// Eine Stufe mit Stand und bester Einheit.
public struct SkillStageProgress: Hashable, Sendable {
    public let stage: SkillStage
    public let state: SkillStageState
    /// Anteil am Ziel aus der besten Einheit, 0…1.
    public let progress: Double
    /// Beste Satzwerte der besten Einheit (Wdh. bzw. Sekunden), absteigend, höchstens `goal.sets` viele.
    public let bestValues: [Double]
    public let lastTrained: Date?
}

/// Fortschritt eines Skills über alle Stufen (CA-01, CA-05).
public struct SkillProgress: Hashable, Sendable, Identifiable {
    public let skill: Skill
    public let stages: [SkillStageProgress]

    public var id: String {
        skill.id
    }

    /// Index der aktuellen Stufe; `nil`, wenn alle Stufen erreicht sind.
    public var currentIndex: Int? {
        stages.firstIndex { $0.state == .current }
    }

    public var achievedCount: Int {
        stages.count { $0.state.isAchieved }
    }

    public var isComplete: Bool {
        achievedCount == stages.count
    }

    /// Mindestens eine Stufe wurde schon trainiert.
    public var isStarted: Bool {
        stages.contains { $0.lastTrained != nil }
    }

    /// Zuletzt trainiert, über alle Stufen.
    public var lastTrained: Date? {
        stages.compactMap(\.lastTrained).max()
    }

    /// Stufe, deren Ziel in den letzten `days` Tagen erreicht wurde: „bereit für die nächste Stufe“.
    public func recentlyAchieved(now: Date = .now, days: Int = 14) -> SkillStage? {
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        return stages.last { progress in
            if case .achieved(let date?) = progress.state { return date >= limit }
            return false
        }?.stage
    }
}

/// Bewertet Skill-Stufen aus dem Verlauf (CA-01).
///
/// Eine Stufe gilt als erreicht, sobald in einem Training `goal.sets` Sätze das Ziel schaffen. Es zählen
/// nur saubere Arbeitssätze ohne Hilfe (kein Band, keine Maschine), damit „erreicht“ wirklich frei heißt.
/// Wer eine spätere Stufe schafft, hat die früheren automatisch erreicht. Dasselbe gilt, sobald jemand
/// an einer späteren Stufe ernsthaft arbeitet (ein sauberer Satz mit mindestens der Hälfte des Zielwerts):
/// Dann gelten alle Stufen davor als geschafft, auch nie geloggte (Jonathan, 17.12.2026).
public enum SkillEvaluator {
    /// Anteil am Zielwert, ab dem ein Satz einer Stufe die früheren Stufen als geschafft markiert.
    public static let workingShare = 0.5

    /// - Parameter sessions: Einheiten je Stufen-ID (`SkillStage.id`).
    public static func evaluate(_ skill: Skill, sessions: [String: [ExerciseSession]]) -> SkillProgress {
        let achievedDates = skill.stages.map { achievedDate(goal: $0.goal, sessions: sessions[$0.id] ?? []) }
        let workingDates = skill.stages.map { workingDate(goal: $0.goal, sessions: sessions[$0.id] ?? []) }
        let highestAchieved = achievedDates.lastIndex { $0 != nil }
        // Höchste Stufe, an der gearbeitet wird: alles darunter gilt als geschafft.
        let highestWorking = workingDates.lastIndex { $0 != nil }
        let firstOpen = max(highestAchieved.map { $0 + 1 } ?? 0, highestWorking ?? 0)
        let stages = skill.stages.enumerated().map { index, stage in
            let stageSessions = sessions[stage.id] ?? []
            let best = bestValues(goal: stage.goal, sessions: stageSessions)
            let state: SkillStageState
            if index < firstOpen {
                state = .achieved(achievedDates[index] ?? coveredDate(index, achieved: achievedDates, working: workingDates))
            } else if index == firstOpen {
                state = .current
            } else {
                state = .locked
            }
            return SkillStageProgress(
                stage: stage,
                state: state,
                progress: state.isAchieved ? 1 : progress(goal: stage.goal, values: best),
                bestValues: best,
                lastTrained: stageSessions.map(\.date).max()
            )
        }
        return SkillProgress(skill: skill, stages: stages)
    }

    /// Datum des ersten Trainings, in dem das Ziel erreicht wurde.
    public static func achievedDate(goal: SkillGoal, sessions: [ExerciseSession]) -> Date? {
        sessions
            .sorted { $0.date < $1.date }
            .first { session in qualifyingValues(goal: goal, in: session).count { $0 >= goal.target } >= goal.sets }?
            .date
    }

    /// Datum des ersten Trainings mit einem gewerteten Satz von mindestens `workingShare` des Zielwerts.
    public static func workingDate(goal: SkillGoal, sessions: [ExerciseSession]) -> Date? {
        let minimum = goal.target * workingShare
        return sessions
            .sorted { $0.date < $1.date }
            .first { session in qualifyingValues(goal: goal, in: session).contains { $0 >= minimum && $0 > 0 } }?
            .date
    }

    /// Ab wann eine nie selbst geschaffte Stufe als geschafft gilt: frühestes Datum, an dem eine spätere
    /// Stufe geschafft oder ernsthaft trainiert wurde.
    private static func coveredDate(_ index: Int, achieved: [Date?], working: [Date?]) -> Date? {
        let later = (achieved.dropFirst(index + 1) + working.dropFirst(index + 1)).compactMap(\.self)
        return later.min()
    }

    /// Werte gewerteter Sätze: sauber, Arbeitssatz, ohne Hilfe.
    public static func qualifyingValues(goal: SkillGoal, in session: ExerciseSession) -> [Double] {
        session.recordSets
            .filter { ($0.values.assistWeight ?? 0) <= 0 }
            .compactMap { goal.value(of: $0.values) }
    }

    /// Die besten `goal.sets` Satzwerte der besten Einheit.
    static func bestValues(goal: SkillGoal, sessions: [ExerciseSession]) -> [Double] {
        sessions
            .map { Array(qualifyingValues(goal: goal, in: $0).sorted(by: >).prefix(goal.sets)) }
            .max { progress(goal: goal, values: $0) < progress(goal: goal, values: $1) } ?? []
    }

    /// Anteil am Ziel: jeder Satz zählt bis zum Zielwert, geteilt durch die Zahl der Zielsätze.
    static func progress(goal: SkillGoal, values: [Double]) -> Double {
        guard goal.target > 0, goal.sets > 0 else { return 0 }
        let sum = values.prefix(goal.sets).reduce(0) { $0 + min($1 / goal.target, 1) }
        return min(sum / Double(goal.sets), 1)
    }
}

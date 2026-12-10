import Domain
import Foundation

/// Eingabe für die Abzeichen (AN-16). Trainingszahlen kommen aus den `WorkoutDigest`s,
/// Skill-Daten liefert die Analytics-Schicht als fertige Daten.
public struct MilestoneInput: Sendable {
    /// Gezählte Trainings, in beliebiger Reihenfolge.
    public var digests: [WorkoutDigest]
    /// Wochenziel an Trainingstagen, wie für die Serie.
    public var weeklyTarget: Int
    /// Erste saubere Wiederholung je Skill-Stufe (`SkillStage.id`).
    public var firstSkillReps: [String: Date]
    /// Wann jede erreichte Skill-Stufe erreicht wurde, eine Angabe je Stufe.
    public var skillStageDates: [Date]
    /// Wann ein Skill vollständig gemeistert wurde, eine Angabe je Skill.
    public var completedSkillDates: [Date]
    /// Zusammengesetztes Wochenziel mit Zuhause-Einheiten; ohne zählt die Serie nur Gym-Tage (`weeklyTarget`).
    public var weeklyGoal: (rule: WeeklyGoalRule, log: ActivityLog)?

    public init(
        digests: [WorkoutDigest],
        weeklyTarget: Int,
        firstSkillReps: [String: Date] = [:],
        skillStageDates: [Date] = [],
        completedSkillDates: [Date] = [],
        weeklyGoal: (rule: WeeklyGoalRule, log: ActivityLog)? = nil
    ) {
        self.digests = digests
        self.weeklyTarget = weeklyTarget
        self.firstSkillReps = firstSkillReps
        self.skillStageDates = skillStageDates
        self.completedSkillDates = completedSkillDates
        self.weeklyGoal = weeklyGoal
    }
}

/// Bewertet alle Abzeichen aus dem Verlauf (AN-16).
///
/// Jedes Abzeichen bekommt das Datum, an dem es erreicht wurde: Die Werte werden chronologisch
/// aufsummiert, bis der Zielwert fällt. So zeigt die Übersicht auch rückwirkend, wann z. B.
/// das 100. Training war, und die Zusammenfassung erkennt, welche Abzeichen im letzten Training neu sind.
public struct MilestoneEvaluator: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .gravity) {
        self.calendar = calendar
    }

    public func evaluate(_ input: MilestoneInput, catalog: [MilestoneDefinition] = MilestoneCatalog.all) -> [Milestone] {
        let digests = input.digests.sorted { $0.startedAt < $1.startedAt }
        let series = Series(
            trainings: digests.map { ($0.startedAt, 1.0) },
            records: digests.filter { $0.personalRecords > 0 }.map { ($0.startedAt, Double($0.personalRecords)) },
            totalVolume: digests.map { ($0.startedAt, $0.volume) },
            skillStages: input.skillStageDates.sorted().map { ($0, 1.0) },
            completedSkills: input.completedSkillDates.sorted().map { ($0, 1.0) }
        )
        let weekVolume = weekVolumeProgress(digests)
        let streak = input.weeklyGoal.map { goalStreakProgress(rule: $0.rule, log: $0.log) }
            ?? streakProgress(digests, target: input.weeklyTarget)

        return catalog.map { definition in
            switch definition.metric {
            case .trainings:
                series.trainings.milestone(definition)
            case .records:
                series.records.milestone(definition)
            case .totalVolume:
                series.totalVolume.milestone(definition)
            case .skillStages:
                series.skillStages.milestone(definition)
            case .completedSkills:
                series.completedSkills.milestone(definition)
            case .weekVolume:
                weekVolume.milestone(definition)
            case .streakWeeks:
                streak.milestone(definition)
            case .firstSkillRep(let stageID):
                Milestone(
                    definition: definition,
                    achievedAt: input.firstSkillReps[stageID],
                    current: input.firstSkillReps[stageID] == nil ? 0 : 1
                )
            }
        }
    }

    // MARK: - Wochenwerte

    /// Höchstes Wochenvolumen; erreicht am Training, mit dem die Woche den Zielwert überschreitet.
    private func weekVolumeProgress(_ digests: [WorkoutDigest]) -> PeakProgress {
        var progress = PeakProgress()
        var week: Date?
        var sum = 0.0
        for digest in digests {
            let start = calendar.startOfWeek(for: digest.startedAt)
            if start != week {
                week = start
                sum = 0
            }
            sum += digest.volume
            progress.record(sum, at: digest.startedAt)
        }
        return progress
    }

    /// Längste Serie nach dem zusammengesetzten Wochenziel, wie `WeeklyGoalRule.streaks`.
    /// Erreicht an dem Tag, mit dem die Woche ihr Ziel schafft; Wochen ganz in Ruhe überbrücken.
    private func goalStreakProgress(rule: WeeklyGoalRule, log: ActivityLog) -> PeakProgress {
        var progress = PeakProgress()
        guard let first = log.days.keys.min(), let last = log.days.keys.max() else { return progress }
        var week = calendar.startOfWeek(for: first)
        let lastWeek = calendar.startOfWeek(for: last)
        var run = 0
        while week <= lastWeek {
            let status = rule.progress(forWeekStarting: week, log: log)
            if !status.isRestWeek {
                if let day = rule.reachedDay(forWeekStarting: week, log: log) {
                    run += 1
                    progress.record(Double(run), at: day)
                } else {
                    run = 0
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 7, to: week) else { break }
            week = calendar.startOfWeek(for: next)
        }
        return progress
    }

    /// Längste Serie in Wochen mit erreichtem Wochenziel, wie `StreakCalculator`.
    /// Erreicht am Trainingstag, mit dem die Woche das Ziel schafft.
    private func streakProgress(_ digests: [WorkoutDigest], target: Int) -> PeakProgress {
        let target = max(target, 1)
        let days = Set(digests.map { calendar.startOfDay(for: $0.startedAt) }).sorted()
        let byWeek = Dictionary(grouping: days) { calendar.startOfWeek(for: $0) }
        var progress = PeakProgress()
        var run = 0
        var lastWeek: Date?
        for week in byWeek.keys.sorted() {
            let weekDays = byWeek[week] ?? []
            guard weekDays.count >= target else { continue }
            let previous = calendar.date(byAdding: .day, value: -7, to: week).map { calendar.startOfWeek(for: $0) }
            run = (lastWeek != nil && previous == lastWeek) ? run + 1 : 1
            lastWeek = week
            // Der Tag, an dem das Ziel in dieser Woche erreicht wurde; Uhrzeit des ersten Trainings an dem Tag.
            let reachedDay = weekDays[target - 1]
            let reachedAt = digests.first { calendar.isDate($0.startedAt, inSameDayAs: reachedDay) }?.startedAt ?? reachedDay
            progress.record(Double(run), at: reachedAt)
        }
        return progress
    }
}

// MARK: - Hilfstypen

/// Aufsummierte Werte über die Zeit; erreicht, sobald die Summe den Zielwert schafft.
private struct CumulativeProgress {
    let points: [(date: Date, value: Double)]

    init(_ points: [(Date, Double)]) {
        self.points = points.map { (date: $0.0, value: $0.1) }
    }

    func milestone(_ definition: MilestoneDefinition) -> Milestone {
        var sum = 0.0
        for point in points {
            sum += point.value
            if sum >= definition.threshold {
                return Milestone(definition: definition, achievedAt: point.date, current: sum)
            }
        }
        return Milestone(definition: definition, achievedAt: nil, current: sum)
    }
}

/// Höchster je erreichter Wert, mit dem Zeitpunkt, an dem eine Schwelle zuerst fiel.
private struct PeakProgress {
    private var steps: [(date: Date, value: Double)] = []
    private(set) var peak = 0.0

    mutating func record(_ value: Double, at date: Date) {
        guard value > peak else { return }
        peak = value
        steps.append((date, value))
    }

    func milestone(_ definition: MilestoneDefinition) -> Milestone {
        let reached = steps.first { $0.value >= definition.threshold }
        return Milestone(definition: definition, achievedAt: reached?.date, current: peak)
    }
}

private struct Series {
    let trainings: CumulativeProgress
    let records: CumulativeProgress
    let totalVolume: CumulativeProgress
    let skillStages: CumulativeProgress
    let completedSkills: CumulativeProgress

    init(
        trainings: [(Date, Double)],
        records: [(Date, Double)],
        totalVolume: [(Date, Double)],
        skillStages: [(Date, Double)],
        completedSkills: [(Date, Double)]
    ) {
        self.trainings = CumulativeProgress(trainings)
        self.records = CumulativeProgress(records)
        self.totalVolume = CumulativeProgress(totalVolume)
        self.skillStages = CumulativeProgress(skillStages)
        self.completedSkills = CumulativeProgress(completedSkills)
    }
}

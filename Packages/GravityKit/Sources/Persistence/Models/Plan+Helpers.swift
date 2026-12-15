import Domain
import Foundation

public extension Plan {
    /// Trainingstage in ihrer Reihenfolge (PL-01, PL-02).
    var orderedDays: [PlanDay] {
        (days ?? []).sorted { $0.order < $1.order }
    }

    /// Laufender Mesozyklus des Plans (PL-03), falls einer aktiv ist.
    var activeMesocycle: Mesocycle? {
        (mesocycleWeeks ?? [])
            .compactMap(\.mesocycle)
            .filter { !$0.isArchived }
            .max { $0.startDate < $1.startDate }
    }
}

public extension PlanDay {
    var orderedExercises: [PlanExercise] {
        (exercises ?? []).sorted { $0.order < $1.order }
    }
}

public extension WorkoutTemplate {
    var orderedExercises: [PlanExercise] {
        (exercises ?? []).sorted { $0.order < $1.order }
    }
}

public extension PlanExercise {
    var orderedSets: [PlannedSet] {
        (plannedSets ?? []).sorted { $0.order < $1.order }
    }

    /// Geplante Sätze ohne Aufwärmsätze.
    var workingSetCount: Int {
        orderedSets.count { $0.type != .warmup }
    }

    /// Wdh.-Zielbereich: im Plan festgelegt, sonst von der Übung.
    var effectiveRepRange: RepRange? {
        repRange ?? exercise?.repRange
    }

    var effectiveTargetRIR: Int? {
        targetRIR ?? exercise?.targetRIR
    }

    var effectiveRestSeconds: Int? {
        restSeconds ?? exercise?.defaultRestSeconds
    }

    /// Geschwister in derselben Liste (Trainingstag oder Vorlage).
    var siblings: [PlanExercise] {
        planDay?.orderedExercises ?? template?.orderedExercises ?? [self]
    }
}

public extension PlannedSet {
    /// Zielwerte als Satzwerte für die Übungsart; `nil`, wenn nichts geplant ist.
    /// Das Gewicht gilt bei Bodyweight-Übungen als Zusatz- bzw. Unterstützungsgewicht.
    func targetValues(for kind: ExerciseKind) -> SetValues? {
        guard targetWeight != nil || targetReps != nil else { return nil }
        switch kind {
        case .weightReps: return SetValues(weight: targetWeight, reps: targetReps)
        case .weightedBodyweight: return SetValues(reps: targetReps, addedWeight: targetWeight)
        case .assistedBodyweight: return SetValues(reps: targetReps, assistWeight: targetWeight)
        case .bodyweight: return targetReps.map { SetValues(reps: $0) }
        case .duration, .cardio: return nil
        }
    }
}

public extension Mesocycle {
    var orderedWeeks: [MesocycleWeek] {
        (weeks ?? []).sorted { $0.index < $1.index }
    }

    /// Woche des Mesozyklus zum Datum (0-basiert) oder `nil`, wenn er noch nicht begonnen hat oder vorbei ist.
    func weekIndex(at date: Date, calendar: Calendar = .current) -> Int? {
        let start = calendar.startOfDay(for: startDate)
        guard let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day,
              days >= 0 else { return nil }
        let index = days / 7
        return index < orderedWeeks.count ? index : nil
    }

    func week(at date: Date, calendar: Calendar = .current) -> MesocycleWeek? {
        weekIndex(at: date, calendar: calendar).map { orderedWeeks[$0] }
    }

    /// Geplante Steigerung gegenüber Woche 1 in Prozent; in der Deload-Woche `nil`.
    func plannedIncreasePercent(inWeek index: Int) -> Double? {
        guard orderedWeeks.indices.contains(index), !orderedWeeks[index].isDeload else { return nil }
        return (weeklyIncreasePercent ?? 0) * Double(index)
    }
}

public extension Exercise {
    /// Hinterlegte Ersatzübungen (EX-10) in ihrer Reihenfolge.
    var orderedAlternatives: [Exercise] {
        (alternatives ?? [])
            .sorted { $0.order < $1.order }
            .compactMap(\.alternative)
            .filter { !$0.isArchived }
    }

    /// Ersatz-Vorschläge: zuerst hinterlegte, dann Übungen mit denselben primären Muskeln (EX-10, WO-14).
    func replacementCandidates(among exercises: [Exercise]) -> [Exercise] {
        let stored = orderedAlternatives
        let primary = muscles(.primary)
        let storedIDs = Set(stored.map(\.id))
        let similar = exercises.filter { candidate in
            candidate.id != id && !candidate.isArchived && !storedIDs.contains(candidate.id)
                && !primary.isEmpty && !candidate.muscles(.primary).isDisjoint(with: primary)
        }
        .sorted { lhs, rhs in
            let lhsOverlap = lhs.muscles(.primary).intersection(primary).count
            let rhsOverlap = rhs.muscles(.primary).intersection(primary).count
            return lhsOverlap == rhsOverlap ? lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending : lhsOverlap > rhsOverlap
        }
        return stored + similar
    }
}

// MARK: - Nächster Plan-Tag

public extension PlanDay {
    /// Beginn des zuletzt abgeschlossenen Trainings dieses Tags, `nil` wenn noch nie trainiert.
    var lastFinishedAt: Date? {
        (workouts ?? []).filter { $0.endedAt != nil }.map(\.startedAt).max()
    }
}

public extension Plan {
    /// Zuletzt abgeschlossenes Training aus diesem Plan, samt Trainingstag.
    var lastFinishedWorkout: (day: PlanDay, workout: Workout)? {
        orderedDays
            .flatMap { day in
                (day.workouts ?? [])
                    .filter { $0.endedAt != nil }
                    .map { (day: day, workout: $0) }
            }
            .max { $0.workout.startedAt < $1.workout.startedAt }
    }

    /// Fälliger Trainingstag des Splits (PL-02), jetzt.
    var nextDay: PlanDay? {
        nextDay(now: .now)
    }

    /// Fälliger Trainingstag des Splits (PL-02). Mit festen Wochentagen der Tag für heute bzw. der nächste Termin
    /// (`nextScheduledDay`), sonst der Tag nach dem zuletzt trainierten, ohne Training der erste.
    func nextDay(now: Date, calendar: Calendar = .current) -> PlanDay? {
        if let scheduled = nextScheduledDay(now: now, calendar: calendar) { return scheduled.day }
        let days = orderedDays
        guard !days.isEmpty else { return nil }
        guard let last = lastFinishedWorkout, let index = days.firstIndex(where: { $0.id == last.day.id }) else {
            return days.first
        }
        return days[(index + 1) % days.count]
    }
}

/// Welcher Tag des Splits dran ist, für Home und die Karte „Als Nächstes“ im Training-Tab (PL-02).
public struct UpNextPlanDay {
    public let plan: Plan
    public let day: PlanDay
    /// Heute schon trainierter Tag dieses Plans, z. B. „Push“, wenn danach „Pull“ dran ist.
    public let doneToday: PlanDay?
    /// Termin von `day` bei festen Wochentagen (heute oder später); `nil`, wenn der Plan nur der Reihe nach läuft.
    public let date: Date?
    /// Gestern oder vorgestern verpasster fester Tag, solange seitdem nicht trainiert wurde (Variante 3C).
    public let missed: ScheduledPlanDay?
    /// `day` hat der Nutzer selbst gewählt (z. B. nochmal Push statt Pull), nicht Gravity vorgeschlagen.
    public var isChosen = false

    /// Derselbe Plan mit einem selbst gewählten Tag. Termin und verpasster Tag gelten dann nicht mehr;
    /// der Vorschlag selbst bleibt unverändert, wenn `chosen` ohnehin dran ist.
    public func choosing(_ chosen: PlanDay) -> UpNextPlanDay {
        guard chosen.id != day.id else { return self }
        return UpNextPlanDay(plan: plan, day: chosen, doneToday: doneToday, date: nil, missed: nil, isChosen: true)
    }

    /// Wie `choosing(_:)`, über die ID eines Tags dieses Plans; unbekannte IDs lassen den Vorschlag stehen.
    public func choosing(dayID: UUID?) -> UpNextPlanDay {
        guard let dayID, let chosen = plan.orderedDays.first(where: { $0.id == dayID }) else { return self }
        return choosing(chosen)
    }

    /// Zuletzt genutzter Plan mit mindestens einem Tag; `nil` ohne Pläne.
    public static func find(in plans: [Plan], now: Date = .now, calendar: Calendar = .current) -> UpNextPlanDay? {
        let sorted = plans.sorted { ($0.lastUsedAt ?? $0.createdAt) > ($1.lastUsedAt ?? $1.createdAt) }
        for plan in sorted where !plan.isArchived {
            guard let day = plan.nextDay(now: now, calendar: calendar) else { continue }
            let last = plan.lastFinishedWorkout
            let doneToday = last.flatMap { calendar.isDate($0.workout.startedAt, inSameDayAs: now) ? $0.day : nil }
            let scheduled = plan.nextScheduledDay(now: now, calendar: calendar)
            // Ist der verpasste Tag ohnehin heute dran, gibt es nichts zu entscheiden.
            let missed = plan.missedScheduledDay(now: now, calendar: calendar).flatMap { $0.day.id == day.id ? nil : $0 }
            return UpNextPlanDay(plan: plan, day: day, doneToday: doneToday, date: scheduled?.date, missed: missed)
        }
        return nil
    }
}

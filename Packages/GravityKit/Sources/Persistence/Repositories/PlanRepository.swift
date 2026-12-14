import Domain
import Foundation
import SwiftData

/// Pläne, Splits, Mesozyklen und Vorlagen (PL-01 bis PL-05). Jede Änderung wird sofort gespeichert.
@MainActor
public protocol PlanRepository: AnyObject {
    /// Nicht archivierte Pläne, zuletzt genutzte zuerst.
    func plans() throws -> [Plan]
    func plan(withID id: UUID) throws -> Plan?
    func planDay(withID id: UUID) throws -> PlanDay?
    @discardableResult
    func createPlan(name: String, dayNames: [String]) throws -> Plan
    func rename(_ plan: Plan, to name: String) throws
    func delete(_ plan: Plan) throws
    /// Kopiert einen Plan mit Tagen, Übungen, Sätzen und Supersätzen, ohne Mesozyklus und Verlauf.
    @discardableResult
    func duplicate(_ plan: Plan) throws -> Plan

    @discardableResult
    func addDay(named name: String, to plan: Plan) throws -> PlanDay
    func rename(_ day: PlanDay, to name: String) throws
    func delete(_ day: PlanDay) throws
    func move(_ day: PlanDay, to index: Int) throws
    /// Legt feste Wochentage für einen Tag fest (1 = Sonntag … 7 = Samstag); leer = nur der Reihe nach.
    /// Ein Wochentag gehört immer nur einem Tag des Plans: Die anderen Tage geben ihn ab.
    func setWeekdays(_ weekdays: Set<Int>, of day: PlanDay) throws
    /// Nächster fälliger Tag im Split (PL-02): mit festen Wochentagen der von heute bzw. der nächste Termin,
    /// sonst der Tag nach dem zuletzt trainierten.
    func nextDay(of plan: Plan) -> PlanDay?

    /// Hängt eine Übung an einen Tag oder eine Vorlage, mit drei Arbeitssätzen als Start.
    @discardableResult
    func addExercise(_ exercise: Exercise, variant: ExerciseVariant?, to day: PlanDay) throws -> PlanExercise
    func remove(_ entry: PlanExercise) throws
    func move(_ entry: PlanExercise, to index: Int) throws
    /// Setzt die Zahl der Arbeitssätze; Aufwärmsätze bleiben erhalten.
    func setWorkingSetCount(_ count: Int, of entry: PlanExercise) throws
    /// Hängt einen Satz an; Typ und Zielwerte kommen vom letzten Satz der Übung.
    @discardableResult
    func addSet(to entry: PlanExercise) throws -> PlannedSet
    /// Entfernt einen geplanten Satz und nummeriert die übrigen neu.
    func remove(_ set: PlannedSet) throws
    /// Verbindet die Übung mit der nächsten zu einem Supersatz bzw. löst ihn (PL-05).
    func toggleSuperset(_ entry: PlanExercise) throws
    /// Speichert direkte Änderungen, z. B. Wdh.-Bereich oder Pause.
    func save() throws

    /// Vorlagen, zuletzt genutzte zuerst (PL-04).
    func templates() throws -> [WorkoutTemplate]
    func template(withID id: UUID) throws -> WorkoutTemplate?
    /// Speichert ein Training mit Übungen, Geräten, Satztypen und Supersätzen als Vorlage (PL-04).
    @discardableResult
    func createTemplate(named name: String, from workout: Workout) throws -> WorkoutTemplate
    func delete(_ template: WorkoutTemplate) throws
    /// Merkt sich die Nutzung für die Sortierung.
    func markUsed(_ template: WorkoutTemplate, at date: Date) throws
    func markUsed(_ plan: Plan, at date: Date) throws

    /// Startet einen Mesozyklus für den Plan; ein laufender wird beendet (PL-03).
    @discardableResult
    func startMesocycle(
        for plan: Plan,
        weeks: Int,
        weeklyIncreasePercent: Double?,
        deloadLastWeek: Bool,
        start: Date
    ) throws -> Mesocycle
    func end(_ mesocycle: Mesocycle) throws
    /// Macht eine Woche des Mesozyklus zur aktuellen, z. B. nach einer Pause oder einem Vorgriff (PL-03).
    func setCurrentWeek(_ index: Int, of mesocycle: Mesocycle, now: Date) throws
}

public enum PlanRepositoryError: Error, Equatable {
    case emptyName
}

@MainActor
public final class SwiftDataPlanRepository: PlanRepository {
    private let context: ModelContext

    public static let defaultWorkingSets = 3

    public init(context: ModelContext) {
        self.context = context
    }

    public func plans() throws -> [Plan] {
        let descriptor = FetchDescriptor<Plan>(predicate: #Predicate<Plan> { !$0.isArchived })
        return try context.fetch(descriptor).sorted { lhs, rhs in
            (lhs.lastUsedAt ?? lhs.createdAt) > (rhs.lastUsedAt ?? rhs.createdAt)
        }
    }

    public func plan(withID id: UUID) throws -> Plan? {
        var descriptor = FetchDescriptor<Plan>(predicate: #Predicate<Plan> { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func planDay(withID id: UUID) throws -> PlanDay? {
        var descriptor = FetchDescriptor<PlanDay>(predicate: #Predicate<PlanDay> { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func createPlan(name: String, dayNames: [String]) throws -> Plan {
        let plan = Plan(name: try Self.cleaned(name))
        context.insert(plan)
        for (index, dayName) in dayNames.enumerated() {
            let day = PlanDay(name: dayName, order: index)
            context.insert(day)
            day.plan = plan
        }
        try context.save()
        return plan
    }

    public func rename(_ plan: Plan, to name: String) throws {
        plan.name = try Self.cleaned(name)
        try context.save()
    }

    public func delete(_ plan: Plan) throws {
        for mesocycle in Set((plan.mesocycleWeeks ?? []).compactMap(\.mesocycle)) {
            context.delete(mesocycle)
        }
        context.delete(plan)
        try context.save()
    }

    public func duplicate(_ plan: Plan) throws -> Plan {
        let copy = Plan(name: String(localized: "\(plan.name) (Kopie)"))
        context.insert(copy)
        for source in plan.orderedDays {
            let day = PlanDay(name: source.name, order: source.order)
            context.insert(day)
            day.plan = copy
            day.weekdaysRaw = source.weekdaysRaw
            for entry in source.orderedExercises {
                let clone = makeEntry(exercise: entry.exercise, variant: entry.variant, order: entry.order)
                clone.planDay = day
                clone.supersetGroup = entry.supersetGroup
                clone.restSeconds = entry.restSeconds
                clone.repRange = entry.repRange
                clone.targetRIR = entry.targetRIR
                for set in entry.orderedSets {
                    let planned = PlannedSet(order: set.order, type: set.type)
                    context.insert(planned)
                    planned.targetReps = set.targetReps
                    planned.targetWeight = set.targetWeight
                    planned.planExercise = clone
                }
            }
        }
        try context.save()
        return copy
    }

    public func save() throws {
        try context.save()
    }

    static func cleaned(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PlanRepositoryError.emptyName }
        return trimmed
    }
}

// MARK: - Trainingstage

extension SwiftDataPlanRepository {
    public func addDay(named name: String, to plan: Plan) throws -> PlanDay {
        let day = PlanDay(name: try Self.cleaned(name), order: (plan.orderedDays.last?.order ?? -1) + 1)
        context.insert(day)
        day.plan = plan
        try context.save()
        return day
    }

    public func rename(_ day: PlanDay, to name: String) throws {
        day.name = try Self.cleaned(name)
        try context.save()
    }

    public func delete(_ day: PlanDay) throws {
        let remaining = (day.plan?.orderedDays ?? []).filter { $0.id != day.id }
        context.delete(day)
        renumber(remaining)
        try context.save()
    }

    public func move(_ day: PlanDay, to index: Int) throws {
        guard let plan = day.plan else { return }
        var ordered = plan.orderedDays.filter { $0.id != day.id }
        ordered.insert(day, at: min(max(index, 0), ordered.count))
        renumber(ordered)
        try context.save()
    }

    public func setWeekdays(_ weekdays: Set<Int>, of day: PlanDay) throws {
        for sibling in day.plan?.orderedDays ?? [] where sibling.id != day.id {
            let remaining = sibling.weekdays.subtracting(weekdays)
            if remaining != sibling.weekdays { sibling.weekdays = remaining }
        }
        day.weekdays = weekdays
        try context.save()
    }

    public func nextDay(of plan: Plan) -> PlanDay? {
        plan.nextDay
    }

    private func renumber(_ days: [PlanDay]) {
        for (index, day) in days.enumerated() {
            day.order = index
        }
    }
}

// MARK: - Übungen im Plan

extension SwiftDataPlanRepository {
    public func addExercise(_ exercise: Exercise, variant: ExerciseVariant?, to day: PlanDay) throws -> PlanExercise {
        let entry = makeEntry(exercise: exercise, variant: variant, order: (day.orderedExercises.last?.order ?? -1) + 1)
        entry.planDay = day
        for index in 0..<Self.defaultWorkingSets {
            addPlannedSet(order: index, type: .working, to: entry)
        }
        try context.save()
        return entry
    }

    public func remove(_ entry: PlanExercise) throws {
        let remaining = entry.siblings.filter { $0.id != entry.id }
        context.delete(entry)
        renumber(remaining)
        normalizeSupersets(remaining)
        try context.save()
    }

    public func move(_ entry: PlanExercise, to index: Int) throws {
        var ordered = entry.siblings.filter { $0.id != entry.id }
        ordered.insert(entry, at: min(max(index, 0), ordered.count))
        renumber(ordered)
        normalizeSupersets(ordered)
        try context.save()
    }

    public func setWorkingSetCount(_ count: Int, of entry: PlanExercise) throws {
        let target = max(count, 1)
        let working = entry.orderedSets.filter { $0.type != .warmup }
        if working.count > target {
            for set in working.suffix(working.count - target) {
                context.delete(set)
            }
        } else if working.count < target {
            let nextOrder = (entry.orderedSets.last?.order ?? -1) + 1
            for offset in 0..<(target - working.count) {
                addPlannedSet(order: nextOrder + offset, type: .working, to: entry)
            }
        }
        try context.save()
    }

    public func addSet(to entry: PlanExercise) throws -> PlannedSet {
        let last = entry.orderedSets.last
        let set = PlannedSet(order: (last?.order ?? -1) + 1, type: last?.type == .warmup ? .working : last?.type ?? .working)
        context.insert(set)
        set.targetReps = last?.targetReps
        set.targetWeight = last?.targetWeight
        set.planExercise = entry
        try context.save()
        return set
    }

    public func remove(_ set: PlannedSet) throws {
        let remaining = (set.planExercise?.orderedSets ?? []).filter { $0.id != set.id }
        context.delete(set)
        for (index, planned) in remaining.enumerated() {
            planned.order = index
        }
        try context.save()
    }

    public func toggleSuperset(_ entry: PlanExercise) throws {
        let ordered = entry.siblings
        guard let index = ordered.firstIndex(where: { $0.id == entry.id }), index + 1 < ordered.count else { return }
        let next = ordered[index + 1]
        if let group = entry.supersetGroup, next.supersetGroup == group {
            next.supersetGroup = nil
            normalizeSupersets(ordered)
        } else {
            let group = entry.supersetGroup ?? next.supersetGroup ?? (ordered.compactMap(\.supersetGroup).max() ?? 0) + 1
            entry.supersetGroup = group
            next.supersetGroup = group
        }
        try context.save()
    }

    func makeEntry(exercise: Exercise?, variant: ExerciseVariant?, order: Int) -> PlanExercise {
        let entry = PlanExercise(order: order)
        context.insert(entry)
        entry.exercise = exercise
        entry.variant = variant
        return entry
    }

    func addPlannedSet(order: Int, type: SetType, to entry: PlanExercise) {
        let set = PlannedSet(order: order, type: type)
        context.insert(set)
        set.planExercise = entry
    }

    private func renumber(_ entries: [PlanExercise]) {
        for (index, entry) in entries.enumerated() {
            entry.order = index
        }
    }

    /// Entfernt Supersatz-Nummern, die nur noch eine Übung verbinden würden.
    private func normalizeSupersets(_ ordered: [PlanExercise]) {
        for (index, entry) in ordered.enumerated() where entry.supersetGroup != nil {
            let previous = index > 0 ? ordered[index - 1].supersetGroup : nil
            let next = index + 1 < ordered.count ? ordered[index + 1].supersetGroup : nil
            if previous != entry.supersetGroup && next != entry.supersetGroup {
                entry.supersetGroup = nil
            }
        }
    }
}

// MARK: - Vorlagen und Mesozyklen

extension SwiftDataPlanRepository {
    public func templates() throws -> [WorkoutTemplate] {
        try context.fetch(FetchDescriptor<WorkoutTemplate>()).sorted { lhs, rhs in
            (lhs.lastUsedAt ?? lhs.createdAt) > (rhs.lastUsedAt ?? rhs.createdAt)
        }
    }

    public func template(withID id: UUID) throws -> WorkoutTemplate? {
        var descriptor = FetchDescriptor<WorkoutTemplate>(predicate: #Predicate<WorkoutTemplate> { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func createTemplate(named name: String, from workout: Workout) throws -> WorkoutTemplate {
        let template = WorkoutTemplate(name: try Self.cleaned(name))
        context.insert(template)
        for (index, source) in workout.orderedExercises.enumerated() {
            let entry = makeEntry(exercise: source.exercise, variant: source.variant, order: index)
            entry.template = template
            entry.supersetGroup = source.supersetGroup
            let groups = source.setGroups.filter { group in group.sets.contains { $0.participant == .user } }
            for (setIndex, group) in groups.enumerated() {
                addPlannedSet(order: setIndex, type: group.type, to: entry)
            }
        }
        try context.save()
        return template
    }

    public func delete(_ template: WorkoutTemplate) throws {
        context.delete(template)
        try context.save()
    }

    public func markUsed(_ template: WorkoutTemplate, at date: Date) throws {
        template.lastUsedAt = date
        try context.save()
    }

    public func markUsed(_ plan: Plan, at date: Date) throws {
        plan.lastUsedAt = date
        try context.save()
    }

    public func startMesocycle(
        for plan: Plan,
        weeks: Int,
        weeklyIncreasePercent: Double?,
        deloadLastWeek: Bool,
        start: Date
    ) throws -> Mesocycle {
        if let running = plan.activeMesocycle {
            running.isArchived = true
        }
        let count = max(weeks, 1)
        let mesocycle = Mesocycle(name: plan.name, startDate: start)
        mesocycle.weeklyIncreasePercent = weeklyIncreasePercent
        context.insert(mesocycle)
        for index in 0..<count {
            let week = MesocycleWeek(index: index, isDeload: deloadLastWeek && count > 1 && index == count - 1)
            context.insert(week)
            week.mesocycle = mesocycle
            week.plan = plan
        }
        try context.save()
        return mesocycle
    }

    public func end(_ mesocycle: Mesocycle) throws {
        mesocycle.isArchived = true
        try context.save()
    }

    public func setCurrentWeek(_ index: Int, of mesocycle: Mesocycle, now: Date) throws {
        let clamped = min(max(index, 0), max(mesocycle.orderedWeeks.count - 1, 0))
        let today = Calendar.current.startOfDay(for: now)
        mesocycle.startDate = Calendar.current.date(byAdding: .day, value: -7 * clamped, to: today) ?? today
        try context.save()
    }
}

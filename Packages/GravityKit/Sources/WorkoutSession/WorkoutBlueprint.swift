import Domain
import Foundation
import Persistence

/// Vorlage für den Start eines Trainings: aus einem Plan-Tag, einer Vorlage oder einem vergangenen Training
/// (PL-01, PL-04). Hält nur Werte und Verweise, damit der Start unabhängig von der Quelle gleich abläuft.
@MainActor
public struct WorkoutBlueprint {
    public struct Entry {
        public let exercise: Exercise
        public let variant: ExerciseVariant?
        public let supersetGroup: Int?
        /// Satztyp je geplantem Satz, in Reihenfolge.
        public let setTypes: [SetType]
    }

    /// Anzeige beim Start, z. B. „Push/Pull · Push“.
    public let title: String
    /// Titel des Trainings im Verlauf; `nil` heißt: aus den Übungen ableiten.
    public let workoutTitle: String?
    public let planDay: PlanDay?
    public let template: WorkoutTemplate?
    public let entries: [Entry]
    /// Zuhause-Vorlage (z. B. Samstagseinheit): Das Training zählt dann als Zuhause-Einheit statt als Gym.
    public var homeRoutine: HomeRoutine?

    public init(title: String, workoutTitle: String?, planDay: PlanDay?, template: WorkoutTemplate? = nil, entries: [Entry]) {
        self.title = title
        self.workoutTitle = workoutTitle
        self.planDay = planDay
        self.template = template
        self.entries = entries
    }

    /// Trainingstag eines Plans.
    public init(day: PlanDay) {
        let planName = day.plan?.name
        self.init(
            title: planName.map { "\($0) · \(day.name)" } ?? day.name,
            workoutTitle: day.name,
            planDay: day,
            entries: Self.entries(from: day.orderedExercises)
        )
    }

    public init(template: WorkoutTemplate) {
        self.init(
            title: template.name,
            workoutTitle: template.name,
            planDay: nil,
            template: template,
            entries: Self.entries(from: template.orderedExercises)
        )
    }

    /// Ein vergangenes Training wiederholen (PL-04): gleiche Übungen, Geräte, Satztypen und Supersätze.
    public init(repeating workout: Workout) {
        let entries = workout.orderedExercises.compactMap { source -> Entry? in
            guard let exercise = source.exercise, !exercise.isArchived else { return nil }
            let groups = source.setGroups.filter { group in group.sets.contains { $0.participant == .user } }
            return Entry(
                exercise: exercise,
                variant: source.variant?.isArchived == false ? source.variant : nil,
                supersetGroup: source.supersetGroup,
                setTypes: groups.map(\.type)
            )
        }
        self.init(title: workout.displayTitle, workoutTitle: workout.title, planDay: workout.planDay, entries: entries)
    }

    /// Zuhause-Einheit, optional mit den Übungen einer Vorlage (z. B. Vorlage „Samstag“).
    public init(homeRoutine: HomeRoutine, template: WorkoutTemplate? = nil) {
        self.init(
            title: homeRoutine.name,
            workoutTitle: homeRoutine.name,
            planDay: nil,
            template: template,
            entries: template.map { Self.entries(from: $0.orderedExercises) } ?? []
        )
        self.homeRoutine = homeRoutine
    }

    private static func entries(from planned: [PlanExercise]) -> [Entry] {
        planned.compactMap { entry in
            guard let exercise = entry.exercise, !exercise.isArchived else { return nil }
            return Entry(
                exercise: exercise,
                variant: entry.variant?.isArchived == false ? entry.variant : nil,
                supersetGroup: entry.supersetGroup,
                setTypes: entry.orderedSets.map(\.type)
            )
        }
    }
}

public extension WorkoutEditor {
    /// Legt Übungen und Sätze aus der Vorlage an. Ohne geplante Sätze gilt die Zahl vom letzten Mal.
    func apply(_ blueprint: WorkoutBlueprint) {
        perform {
            workout.planDay = blueprint.planDay
            workout.title = blueprint.workoutTitle
            if let routine = blueprint.homeRoutine {
                workout.trainingKind = .home
                workout.routineID = routine.id
            }
            // Für die Sortierung „zuletzt genutzt“ in der Trainingsübersicht. Ein nachgetragenes Training
            // liegt in der Vergangenheit und schiebt den Zeitpunkt nicht zurück.
            if let plan = blueprint.planDay?.plan, (plan.lastUsedAt ?? .distantPast) < workout.startedAt {
                plan.lastUsedAt = workout.startedAt
            }
            if let template = blueprint.template, (template.lastUsedAt ?? .distantPast) < workout.startedAt {
                template.lastUsedAt = workout.startedAt
            }
            for item in blueprint.entries {
                let entry = try workouts.addExercise(item.exercise, variant: item.variant, to: workout)
                entry.supersetGroup = item.supersetGroup
                let types = item.setTypes.isEmpty ? [SetType](repeating: .working, count: 3) : item.setTypes
                for type in types {
                    try workouts.addSet(to: entry, type: type, sides: sides(for: item.exercise))
                }
            }
            try workouts.save()
        }
    }
}

public extension WorkoutBlueprint {
    /// Max-Test (CA-09): je Übung ein Satz vom Typ „Max-Test“.
    init(maxTest exercises: [Exercise]) {
        let title = String(localized: "Max-Test")
        self.init(
            title: title,
            workoutTitle: title,
            planDay: nil,
            entries: exercises.map { Entry(exercise: $0, variant: nil, supersetGroup: nil, setTypes: [.maxTest]) }
        )
    }
}

import Domain
import Foundation
import SwiftData

extension SchemaV7 {
    /// Trainingsplan bzw. Split: geordnete Abfolge von Trainingstagen (PL-01, PL-02).
    @Model
    public final class Plan {
        public var id: UUID = UUID()
        public var name: String = ""
        public var isArchived: Bool = false
        public var createdAt: Date = Date.now
        public var lastUsedAt: Date?

        @Relationship(deleteRule: .cascade, inverse: \PlanDay.plan)
        public var days: [PlanDay]? = []

        @Relationship(inverse: \MesocycleWeek.plan)
        public var mesocycleWeeks: [MesocycleWeek]? = []

        public init(name: String) {
            self.name = name
        }
    }

    /// Ein Trainingstag, z. B. „Push“ (PL-01).
    @Model
    public final class PlanDay {
        public var id: UUID = UUID()
        public var name: String = ""
        public var order: Int = 0
        /// Feste Wochentage (V6), z. B. "2,6" für Montag und Freitag; Zählung wie `Calendar` (1 = Sonntag … 7 = Samstag).
        /// `nil` oder leer = Tag rotiert nur der Reihe nach. Gelesen über `PlanDay.weekdays`.
        public var weekdaysRaw: String?

        public var plan: Plan?

        @Relationship(deleteRule: .cascade, inverse: \PlanExercise.planDay)
        public var exercises: [PlanExercise]? = []

        @Relationship(inverse: \Workout.planDay)
        public var workouts: [Workout]? = []

        public init(name: String, order: Int) {
            self.name = name
            self.order = order
        }
    }

    /// Übung in einem Trainingstag oder einer Vorlage (PL-01, PL-04, PL-05).
    @Model
    public final class PlanExercise {
        public var id: UUID = UUID()
        public var order: Int = 0
        /// Übungen mit gleicher Nummer bilden einen Supersatz bzw. Zirkel (PL-05).
        public var supersetGroup: Int?
        public var restSeconds: Int?
        public var repRangeLower: Int?
        public var repRangeUpper: Int?
        public var targetRIR: Int?

        public var exercise: Exercise?
        public var variant: ExerciseVariant?
        public var planDay: PlanDay?
        public var template: WorkoutTemplate?

        @Relationship(deleteRule: .cascade, inverse: \PlannedSet.planExercise)
        public var plannedSets: [PlannedSet]? = []

        public init(order: Int) {
            self.order = order
        }

        public var repRange: RepRange? {
            get {
                guard let repRangeLower, let repRangeUpper else { return nil }
                return RepRange(lower: repRangeLower, upper: repRangeUpper)
            }
            set {
                repRangeLower = newValue?.lower
                repRangeUpper = newValue?.upper
            }
        }
    }

    /// Geplanter Satz einer Plan-Übung.
    @Model
    public final class PlannedSet {
        public var id: UUID = UUID()
        public var order: Int = 0
        public var typeRaw: String = SetType.working.rawValue
        public var targetReps: Int?
        /// Zielgewicht in kg.
        public var targetWeight: Double?

        public var planExercise: PlanExercise?

        public init(order: Int, type: SetType = .working) {
            self.order = order
            self.typeRaw = type.rawValue
        }

        public var type: SetType {
            get { SetType(rawValue: typeRaw) ?? .working }
            set { typeRaw = newValue.rawValue }
        }
    }

    /// Mesozyklus über mehrere Wochen mit optionaler Deload-Woche (PL-03).
    @Model
    public final class Mesocycle {
        public var id: UUID = UUID()
        public var name: String = ""
        public var startDate: Date = Date.now
        /// Geplante Steigerung pro Woche in Prozent.
        public var weeklyIncreasePercent: Double?
        public var isArchived: Bool = false

        @Relationship(deleteRule: .cascade, inverse: \MesocycleWeek.mesocycle)
        public var weeks: [MesocycleWeek]? = []

        public init(name: String, startDate: Date) {
            self.name = name
            self.startDate = startDate
        }
    }

    /// Eine Woche in einem Mesozyklus.
    @Model
    public final class MesocycleWeek {
        public var id: UUID = UUID()
        public var index: Int = 0
        public var isDeload: Bool = false

        public var mesocycle: Mesocycle?
        public var plan: Plan?

        public init(index: Int, isDeload: Bool = false) {
            self.index = index
            self.isDeload = isDeload
        }
    }

    /// Vorlage, z. B. aus einem vergangenen Training gespeichert (PL-04).
    @Model
    public final class WorkoutTemplate {
        public var id: UUID = UUID()
        public var name: String = ""
        public var createdAt: Date = Date.now
        public var lastUsedAt: Date?

        @Relationship(deleteRule: .cascade, inverse: \PlanExercise.template)
        public var exercises: [PlanExercise]? = []

        public init(name: String) {
            self.name = name
        }
    }
}

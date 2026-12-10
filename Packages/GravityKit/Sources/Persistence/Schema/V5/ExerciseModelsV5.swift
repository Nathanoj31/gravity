import Domain
import Foundation
import SwiftData

extension SchemaV5 {
    /// Eine Übung, z. B. „Bankdrücken“ (EX-01).
    @Model
    public final class Exercise {
        public var id: UUID = UUID()
        public var name: String = ""
        public var kindRaw: String = ExerciseKind.weightReps.rawValue
        public var equipmentRaw: String = Equipment.barbell.rawValue
        public var isUnilateral: Bool = false
        public var isFavorite: Bool = false
        public var isArchived: Bool = false
        /// Mitgelieferte Grundübung (EX-02) statt selbst angelegt.
        public var isBuiltIn: Bool = false
        public var defaultRestSeconds: Int?
        public var repRangeLower: Int?
        public var repRangeUpper: Int?
        public var targetRIR: Int?
        /// Geräte-Einstellungen wie Sitz oder Lehne, wenn die Übung keine eigene Variante hat (`MachineSettings`). Seit V3.
        public var machineSettingsRaw: String?
        /// Stufe einer Skill-Progression, z. B. `planche.tuck` (`SkillStage.id`). Seit V4.
        public var skillStageRaw: String?
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .cascade, inverse: \ExerciseVariant.exercise)
        public var variants: [ExerciseVariant]? = []

        @Relationship(deleteRule: .cascade, inverse: \MuscleTarget.exercise)
        public var muscleTargets: [MuscleTarget]? = []

        @Relationship(deleteRule: .cascade, inverse: \ExerciseNote.exercise)
        public var notes: [ExerciseNote]? = []

        /// Ersatzübungen, die für diese Übung hinterlegt sind (EX-10).
        @Relationship(deleteRule: .cascade, inverse: \ExerciseAlternative.exercise)
        public var alternatives: [ExerciseAlternative]? = []

        /// Gegenrichtung: Einträge, in denen diese Übung als Ersatz für eine andere dient.
        @Relationship(deleteRule: .cascade, inverse: \ExerciseAlternative.alternative)
        public var alternativeFor: [ExerciseAlternative]? = []

        @Relationship(inverse: \WorkoutExercise.exercise)
        public var workoutExercises: [WorkoutExercise]? = []

        @Relationship(inverse: \PlanExercise.exercise)
        public var planExercises: [PlanExercise]? = []

        public init(
            name: String,
            kind: ExerciseKind = .weightReps,
            equipment: Equipment = .barbell,
            isUnilateral: Bool = false
        ) {
            self.name = name
            self.kindRaw = kind.rawValue
            self.equipmentRaw = equipment.rawValue
            self.isUnilateral = isUnilateral
        }

        public var kind: ExerciseKind {
            get { ExerciseKind(rawValue: kindRaw) ?? .weightReps }
            set { kindRaw = newValue.rawValue }
        }

        public var equipment: Equipment {
            get { Equipment(rawValue: equipmentRaw) ?? .other }
            set { equipmentRaw = newValue.rawValue }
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

    /// Ein konkretes Gerät bzw. eine Ausführung einer Übung (EX-05, EX-06, EX-07).
    @Model
    public final class ExerciseVariant {
        public var id: UUID = UUID()
        public var name: String = ""
        public var equipmentRaw: String = Equipment.machine.rawValue
        /// Kleinster Gewichtsschritt in kg (z. B. 2,5 oder Steckgewicht 5).
        public var weightStep: Double = 2.5
        /// Stangengewicht in kg bei Langhantel und plate-loaded Geräten.
        public var barWeight: Double?
        public var isPlateLoaded: Bool = false
        /// Kleinstes Gewicht am Steckgewicht in kg, z. B. 5. Seit V2.
        public var minimumWeight: Double?
        /// Größtes Gewicht am Steckgewicht in kg, z. B. 100. Seit V2.
        public var maximumWeight: Double?
        /// Zusatzgewicht, das sich auf jede Stufe stecken lässt (z. B. 2,5 kg Magnetscheibe). Seit V2.
        public var addOnWeight: Double?
        /// Eigene Gewichtsliste für unregelmäßige Steckgewichte, Kilogramm durch „;“ getrennt. Seit V2.
        public var customWeightsRaw: String?
        /// Geräte-Einstellungen wie Sitz oder Lehne für dieses Gerät (`MachineSettings`). Seit V3.
        public var machineSettingsRaw: String?
        /// Umrechnung auf die Referenz-Variante: `normiert = gewicht × Faktor + Versatz`.
        public var conversionFactor: Double = 1.0
        public var conversionOffset: Double = 0.0
        public var isArchived: Bool = false
        public var createdAt: Date = Date.now

        public var exercise: Exercise?

        @Relationship(inverse: \ExerciseNote.variant)
        public var notes: [ExerciseNote]? = []

        @Relationship(inverse: \WorkoutExercise.variant)
        public var workoutExercises: [WorkoutExercise]? = []

        @Relationship(inverse: \PlanExercise.variant)
        public var planExercises: [PlanExercise]? = []

        public init(name: String, equipment: Equipment = .machine, weightStep: Double = 2.5) {
            self.name = name
            self.equipmentRaw = equipment.rawValue
            self.weightStep = weightStep
        }

        public var equipment: Equipment {
            get { Equipment(rawValue: equipmentRaw) ?? .other }
            set { equipmentRaw = newValue.rawValue }
        }
    }

    /// Ein Muskel, den eine Übung trainiert, primär oder sekundär.
    @Model
    public final class MuscleTarget {
        public var id: UUID = UUID()
        public var muscleRaw: String = MuscleGroup.chest.rawValue
        public var roleRaw: String = MuscleRole.primary.rawValue

        public var exercise: Exercise?

        public init(muscle: MuscleGroup, role: MuscleRole) {
            self.muscleRaw = muscle.rawValue
            self.roleRaw = role.rawValue
        }

        public var muscle: MuscleGroup? {
            MuscleGroup(rawValue: muscleRaw)
        }

        public var role: MuscleRole {
            get { MuscleRole(rawValue: roleRaw) ?? .primary }
            set { roleRaw = newValue.rawValue }
        }
    }

    /// Trainingsnotiz pro Übung oder pro Gerät, z. B. Sitzeinstellung (EX-08).
    @Model
    public final class ExerciseNote {
        public var id: UUID = UUID()
        public var text: String = ""
        public var createdAt: Date = Date.now
        public var updatedAt: Date = Date.now

        public var exercise: Exercise?
        /// Gesetzt, wenn die Notiz nur für ein bestimmtes Gerät gilt.
        public var variant: ExerciseVariant?

        public init(text: String) {
            self.text = text
        }
    }

    /// Hinterlegte Ersatzübung (EX-10): `alternative` kann `exercise` ersetzen.
    @Model
    public final class ExerciseAlternative {
        public var id: UUID = UUID()
        public var order: Int = 0

        public var exercise: Exercise?
        public var alternative: Exercise?

        public init(order: Int = 0) {
            self.order = order
        }
    }
}

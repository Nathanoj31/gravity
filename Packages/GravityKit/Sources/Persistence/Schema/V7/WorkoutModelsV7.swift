import Domain
import Foundation
import SwiftData

extension SchemaV7 {
    /// Eine Trainingseinheit. Existiert ab dem Start in der Datenbank (WO-22).
    @Model
    public final class Workout {
        public var id: UUID = UUID()
        public var title: String?
        public var startedAt: Date = Date.now
        /// `nil`, solange das Training läuft.
        public var endedAt: Date?
        public var sourceRaw: String = WorkoutSource.live.rawValue
        /// Spindnummer (WO-02).
        public var lockerNumber: String?
        public var notes: String?
        /// Name des Trainingspartners (WO-17).
        public var partnerName: String?
        /// ID des zugehörigen Apple-Health-Workouts, verhindert doppelte Importe.
        public var healthKitID: String?
        /// Angelegte Weste oder Gürtel, gilt für alle folgenden Bodyweight-Sätze (`WornLoad`, z. B. `vest:10`). Seit V4.
        public var wornLoadRaw: String?
        /// Trainingsart (`TrainingKind`); `nil` = vor V5 angelegt, gilt als Gym. Seit V5.
        public var trainingKindRaw: String?
        /// Kennung der Zuhause-Vorlage (`HomeRoutine`, z. B. `handstand`), nur bei Zuhause-Einheiten. Seit V5.
        public var routineID: String?

        public var planDay: PlanDay?

        @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workout)
        public var exercises: [WorkoutExercise]? = []

        public init(startedAt: Date = .now, source: WorkoutSource = .live) {
            self.startedAt = startedAt
            self.sourceRaw = source.rawValue
        }

        public var source: WorkoutSource {
            get { WorkoutSource(rawValue: sourceRaw) ?? .live }
            set { sourceRaw = newValue.rawValue }
        }

        public var isActive: Bool {
            endedAt == nil
        }
    }

    /// Eine Übung innerhalb eines Trainings.
    @Model
    public final class WorkoutExercise {
        public var id: UUID = UUID()
        public var order: Int = 0
        public var supersetGroup: Int?
        /// Wurde per „Gerät belegt“ nach hinten geschoben (WO-13).
        public var skippedBecauseBusy: Bool = false

        public var workout: Workout?
        public var exercise: Exercise?
        public var variant: ExerciseVariant?

        @Relationship(deleteRule: .cascade, inverse: \SetEntry.workoutExercise)
        public var sets: [SetEntry]? = []

        public init(order: Int) {
            self.order = order
        }
    }

    /// Ein erfasster Satz. Felder sind je nach Übungstyp belegt (EX-03, WO-03 bis WO-10).
    @Model
    public final class SetEntry {
        public var id: UUID = UUID()
        public var order: Int = 0
        public var typeRaw: String = SetType.working.rawValue
        /// Gewicht in kg.
        public var weight: Double?
        public var reps: Int?
        /// Reps in Reserve, 0–4 (4 bedeutet „4+“).
        public var rir: Int?
        public var sideRaw: String = SetSide.both.rawValue
        public var participantRaw: String = SetParticipant.user.rawValue
        /// Körpergewicht in kg zum Zeitpunkt des Satzes (WO-09).
        public var bodyweightSnapshot: Double?
        /// Zusatzgewicht in kg bei Körpergewicht + Zusatz.
        public var addedWeight: Double?
        /// Unterstützung in kg bei Körpergewicht mit Unterstützung.
        public var assistWeight: Double?
        public var durationSeconds: Double?
        public var distanceMeters: Double?
        /// Steigung in Prozent.
        public var incline: Double?
        /// Geschwindigkeit in Metern pro Sekunde.
        public var speedMetersPerSecond: Double?
        public var watts: Double?
        public var level: Int?
        /// Teilwiederholungen nach den vollen Wdh. (z. B. „8 + 2“). Zählen nicht ins Volumen und nicht ins 1RM. Seit V2.
        public var partialReps: Int?
        /// Griff (`Grip`); `nil` = Standardgriff. Seit V4.
        public var gripRaw: String?
        /// Ausführung (`RepQuality`); `nil` = sauber. Seit V4.
        public var repQualityRaw: String?
        /// Band als Hilfe (`ResistanceBand`); die kg stehen in `assistWeight`. Seit V4.
        public var bandRaw: String?
        /// Herkunft des Zusatzgewichts (`WornLoadKind`); die kg stehen in `addedWeight`. Seit V4.
        public var wornLoadRaw: String?
        /// Anzahl Hanteln, für die `weight` je Stück gilt (2 = Kurzhanteln „je Hand“); `nil` = Gewicht gesamt. Seit V7.
        public var implementCount: Int?
        /// `nil`, solange der Satz nicht abgehakt ist.
        public var completedAt: Date?

        public var workoutExercise: WorkoutExercise?

        public init(order: Int, type: SetType = .working) {
            self.order = order
            self.typeRaw = type.rawValue
        }

        public var type: SetType {
            get { SetType(rawValue: typeRaw) ?? .working }
            set { typeRaw = newValue.rawValue }
        }

        public var side: SetSide {
            get { SetSide(rawValue: sideRaw) ?? .both }
            set { sideRaw = newValue.rawValue }
        }

        public var participant: SetParticipant {
            get { SetParticipant(rawValue: participantRaw) ?? .user }
            set { participantRaw = newValue.rawValue }
        }

        public var isCompleted: Bool {
            completedAt != nil
        }
    }
}

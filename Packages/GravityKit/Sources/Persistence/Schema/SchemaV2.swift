import SwiftData

/// Zweite Version des Datenmodells (NF-09): Geräte-Gewichte je Variante und Teilwiederholungen je Satz.
///
/// Regeln für den iCloud-Sync (docs/architecture.md, Abschnitt 3.1):
/// - Jedes Attribut ist optional oder hat einen Standardwert.
/// - Alle Beziehungen sind optional und haben eine Gegenrichtung (`inverse`).
/// - Keine `@Attribute(.unique)`-Felder; Eindeutigkeit über `id: UUID` in den Repositories.
/// - Gewichte in Kilogramm, Distanzen in Metern.
/// - Aufzählungen werden als `String`-Rohwert gespeichert (`…Raw`) und über
///   typisierte, berechnete Eigenschaften gelesen. So bleiben neue Fälle abwärtskompatibel.
///
/// Änderungen sind nur hinzufügend erlaubt: neue Version `SchemaV3` anlegen und in `GravityMigrationPlan` eintragen.
/// `SchemaV1` bleibt unverändert stehen, damit bestehende Daten migriert werden können.
public enum SchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    public static var models: [any PersistentModel.Type] {
        [
            Exercise.self,
            ExerciseVariant.self,
            MuscleTarget.self,
            ExerciseNote.self,
            ExerciseAlternative.self,
            Plan.self,
            PlanDay.self,
            PlanExercise.self,
            PlannedSet.self,
            Mesocycle.self,
            MesocycleWeek.self,
            WorkoutTemplate.self,
            Workout.self,
            WorkoutExercise.self,
            SetEntry.self,
            BodyMeasurement.self,
            PainNote.self,
            PlateInventory.self,
            BarProfile.self,
            ImportRecord.self,
        ]
    }
}

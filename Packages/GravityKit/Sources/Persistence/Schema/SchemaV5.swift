import SwiftData

/// Fünfte Version des Datenmodells (NF-09): Trainingsart je Training (Gym, Zuhause, GtG) und Kennung der Zuhause-Vorlage.
///
/// Regeln für den iCloud-Sync (docs/architecture.md, Abschnitt 3.1):
/// - Jedes Attribut ist optional oder hat einen Standardwert.
/// - Alle Beziehungen sind optional und haben eine Gegenrichtung (`inverse`).
/// - Keine `@Attribute(.unique)`-Felder; Eindeutigkeit über `id: UUID` in den Repositories.
/// - Gewichte in Kilogramm, Distanzen in Metern.
/// - Aufzählungen werden als `String`-Rohwert gespeichert (`…Raw`) und über
///   typisierte, berechnete Eigenschaften gelesen. So bleiben neue Fälle abwärtskompatibel.
///
/// Änderungen sind nur hinzufügend erlaubt: neue Version `SchemaV6` anlegen und in `GravityMigrationPlan` eintragen.
/// `SchemaV1` bis `SchemaV4` bleiben unverändert stehen, damit bestehende Daten migriert werden können.
public enum SchemaV5: VersionedSchema {
    public static var versionIdentifier: Schema.Version {
        Schema.Version(5, 0, 0)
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

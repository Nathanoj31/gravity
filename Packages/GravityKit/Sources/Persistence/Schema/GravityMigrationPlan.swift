import SwiftData

/// Aktuelle Schema-Version. Beim Anlegen einer neuen Version hier umstellen.
public typealias CurrentSchema = SchemaV7

/// Migrationsplan für alle Schema-Versionen (NF-09).
///
/// Neue Version ergänzen:
/// 1. Ordner der aktuellen Version kopieren (z. B. `V2` → `V3`) und nur hinzufügend ändern.
/// 2. In `schemas` anhängen und eine `MigrationStage.lightweight(fromVersion:toVersion:)` ergänzen.
/// 3. `CurrentSchema` und die Typ-Aliase in `Models.swift` auf die neue Version umstellen.
/// 4. Migrationstest in `PersistenceTests` ergänzen.
public enum GravityMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self]
    }

    public static var stages: [MigrationStage] {
        [v1ToV2, v2ToV3, v3ToV4, v4ToV5, v5ToV6, v6ToV7]
    }

    /// V2 ergänzt nur optionale Felder: Geräte-Gewichte je Variante und Teilwiederholungen je Satz.
    static var v1ToV2: MigrationStage {
        .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)
    }

    /// V3 ergänzt nur optionale Felder: Geräte-Einstellungen (Sitz, Lehne …) je Übung und Variante.
    static var v2ToV3: MigrationStage {
        .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self)
    }

    /// V4 ergänzt nur optionale Felder: Griff, Sauberkeit, Band und Weste je Satz, angelegte Zusatzlast je Training
    /// und Skill-Stufe je Übung (Calisthenics).
    static var v3ToV4: MigrationStage {
        .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self)
    }

    /// V5 ergänzt nur optionale Felder: Trainingsart (Gym, Zuhause, GtG) und Kennung der Zuhause-Vorlage je Training.
    static var v4ToV5: MigrationStage {
        .lightweight(fromVersion: SchemaV4.self, toVersion: SchemaV5.self)
    }

    /// V6 ergänzt nur ein optionales Feld: feste Wochentage je Trainingstag eines Plans.
    static var v5ToV6: MigrationStage {
        .lightweight(fromVersion: SchemaV5.self, toVersion: SchemaV6.self)
    }

    /// V7 ergänzt nur ein optionales Feld: Anzahl Hanteln je Satz (Kurzhantel-Gewicht „je Hand“).
    static var v6ToV7: MigrationStage {
        .lightweight(fromVersion: SchemaV6.self, toVersion: SchemaV7.self)
    }
}

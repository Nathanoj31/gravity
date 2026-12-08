import SwiftData

/// Aktuelle Schema-Version. Beim Anlegen einer neuen Version hier umstellen.
public typealias CurrentSchema = SchemaV2

/// Migrationsplan für alle Schema-Versionen (NF-09).
///
/// Neue Version ergänzen:
/// 1. Ordner der aktuellen Version kopieren (z. B. `V2` → `V3`) und nur hinzufügend ändern.
/// 2. In `schemas` anhängen und eine `MigrationStage.lightweight(fromVersion:toVersion:)` ergänzen.
/// 3. `CurrentSchema` und die Typ-Aliase in `Models.swift` auf die neue Version umstellen.
/// 4. Migrationstest in `PersistenceTests` ergänzen.
public enum GravityMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self]
    }

    public static var stages: [MigrationStage] {
        [v1ToV2]
    }

    /// V2 ergänzt nur optionale Felder: Geräte-Gewichte je Variante und Teilwiederholungen je Satz.
    static var v1ToV2: MigrationStage {
        .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)
    }
}

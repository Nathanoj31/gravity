import SwiftData

/// Aktuelle Schema-Version. Beim Anlegen von `SchemaV2` hier umstellen.
public typealias CurrentSchema = SchemaV1

/// Migrationsplan für alle Schema-Versionen (NF-09).
///
/// Neue Version ergänzen:
/// 1. `SchemaV2` mit den geänderten Modellen anlegen (nur hinzufügende Änderungen).
/// 2. In `schemas` anhängen und eine `MigrationStage.lightweight(fromVersion:toVersion:)` ergänzen.
/// 3. `CurrentSchema` und die Typ-Aliase in `Models.swift` auf `SchemaV2` umstellen.
/// 4. Migrationstest in `PersistenceTests` ergänzen.
public enum GravityMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }

    public static var stages: [MigrationStage] {
        []
    }
}

import Persistence
import SwiftData
import Testing

/// Prüft die Regeln für den iCloud-Sync (architecture.md, Abschnitt 3.1) am echten Schema,
/// damit ein Verstoß schon im Test auffällt und nicht erst beim Sync auf dem iPhone.
struct SchemaTests {
    private let schema = Schema(versionedSchema: CurrentSchema.self)

    @Test func containsAllModels() {
        #expect(schema.entities.count == CurrentSchema.models.count)
    }

    @Test func noAttributeIsUnique() {
        for entity in schema.entities {
            for attribute in entity.attributes {
                #expect(!attribute.isUnique, "\(entity.name).\(attribute.name) darf nicht unique sein")
            }
        }
    }

    @Test func allRelationshipsAreOptionalWithInverse() {
        for entity in schema.entities {
            for relationship in entity.relationships {
                #expect(relationship.isOptional, "\(entity.name).\(relationship.name) muss optional sein")
                #expect(relationship.inverseName != nil, "\(entity.name).\(relationship.name) braucht eine Gegenrichtung")
            }
        }
    }

    @Test func migrationPlanEndsWithCurrentSchema() throws {
        let last = try #require(GravityMigrationPlan.schemas.last)
        #expect(last.versionIdentifier == CurrentSchema.versionIdentifier)
    }

    @Test @MainActor func inMemoryContainerOpens() throws {
        let container = try GravityModelContainer.make(.inMemory)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Workout>()) == 0)
    }
}

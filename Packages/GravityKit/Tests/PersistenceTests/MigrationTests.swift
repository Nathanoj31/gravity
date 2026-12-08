import Domain
import Foundation
import Persistence
import SwiftData
import Testing

/// Prüft, dass eine Datenbank aus Schema V1 ohne Datenverlust auf V2 migriert (NF-09).
@MainActor
struct MigrationTests {
    @Test func migratesV1StoreToV2() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Gravity.store")

        // Alte App: Daten mit Schema V1 anlegen.
        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = container.mainContext
            let exercise = SchemaV1.Exercise(name: "Butterfly", equipment: .machine)
            let variant = SchemaV1.ExerciseVariant(name: "Marke A", weightStep: 5)
            context.insert(exercise)
            context.insert(variant)
            variant.exercise = exercise
            let set = SchemaV1.SetEntry(order: 0)
            set.weight = 40
            set.reps = 10
            context.insert(set)
            try context.save()
        }

        // Neue App: dieselbe Datei mit Migrationsplan öffnen.
        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: GravityMigrationPlan.self, configurations: [configuration])
        let context = container.mainContext

        let variant = try #require(try context.fetch(FetchDescriptor<ExerciseVariant>()).first)
        #expect(variant.name == "Marke A")
        #expect(variant.weightStep == 5)
        #expect(variant.exercise?.name == "Butterfly")
        #expect(variant.minimumWeight == nil)
        #expect(variant.customWeightsRaw == nil)

        let set = try #require(try context.fetch(FetchDescriptor<SetEntry>()).first)
        #expect(set.weight == 40)
        #expect(set.reps == 10)
        #expect(set.partialReps == nil)
    }
}

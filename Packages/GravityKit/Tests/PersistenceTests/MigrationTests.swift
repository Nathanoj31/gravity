import Domain
import Foundation
import Persistence
import SwiftData
import Testing

/// Prüft, dass ältere Datenbanken ohne Datenverlust auf die aktuelle Version migrieren (NF-09).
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
        #expect(variant.machineSettingsRaw == nil)

        let set = try #require(try context.fetch(FetchDescriptor<SetEntry>()).first)
        #expect(set.weight == 40)
        #expect(set.reps == 10)
        #expect(set.partialReps == nil)
    }

    @Test func migratesV2StoreToV3() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Gravity.store")

        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = container.mainContext
            let exercise = SchemaV2.Exercise(name: "Beinpresse", equipment: .machine)
            let variant = SchemaV2.ExerciseVariant(name: "Marke B", weightStep: 5)
            variant.customWeightsRaw = "10;20;35"
            context.insert(exercise)
            context.insert(variant)
            variant.exercise = exercise
            try context.save()
        }

        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: GravityMigrationPlan.self, configurations: [configuration])
        let context = container.mainContext

        let variant = try #require(try context.fetch(FetchDescriptor<ExerciseVariant>()).first)
        #expect(variant.customWeightsRaw == "10;20;35")
        #expect(variant.machineSettingsRaw == nil)
        #expect(variant.exercise?.machineSettingsRaw == nil)
    }

    @Test func migratesV3StoreToV4() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Gravity.store")

        do {
            let schema = Schema(versionedSchema: SchemaV3.self)
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = container.mainContext
            let exercise = SchemaV3.Exercise(name: "Klimmzüge", equipment: .bodyweight)
            exercise.machineSettingsRaw = "Stange|hoch"
            let workout = SchemaV3.Workout(startedAt: .now)
            workout.lockerNumber = "42"
            let set = SchemaV3.SetEntry(order: 0)
            set.reps = 8
            set.addedWeight = 10
            context.insert(exercise)
            context.insert(workout)
            context.insert(set)
            try context.save()
        }

        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: GravityMigrationPlan.self, configurations: [configuration])
        let context = container.mainContext

        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>()).first)
        #expect(exercise.name == "Klimmzüge")
        #expect(exercise.machineSettingsRaw == "Stange|hoch")
        #expect(exercise.skillStageRaw == nil)

        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first)
        #expect(workout.lockerNumber == "42")
        #expect(workout.wornLoad == nil)

        let set = try #require(try context.fetch(FetchDescriptor<SetEntry>()).first)
        #expect(set.reps == 8)
        #expect(set.addedWeight == 10)
        #expect(set.technique == .standard)
    }

    @Test func migratesV4StoreToV5() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Gravity.store")

        do {
            let schema = Schema(versionedSchema: SchemaV4.self)
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let workout = SchemaV4.Workout(startedAt: .now)
            workout.wornLoadRaw = "vest:10"
            container.mainContext.insert(workout)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: GravityMigrationPlan.self, configurations: [configuration])
        let workout = try #require(try container.mainContext.fetch(FetchDescriptor<Workout>()).first)
        #expect(workout.wornLoadRaw == "vest:10")
        #expect(workout.trainingKindRaw == nil)
        #expect(workout.trainingKind == .gym)
        #expect(workout.routineID == nil)
    }

    @Test func migratesV5StoreToV6() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Gravity.store")

        do {
            let schema = Schema(versionedSchema: SchemaV5.self)
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let plan = SchemaV5.Plan(name: "PPL")
            let day = SchemaV5.PlanDay(name: "Push", order: 0)
            container.mainContext.insert(plan)
            container.mainContext.insert(day)
            day.plan = plan
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: GravityMigrationPlan.self, configurations: [configuration])
        let day = try #require(try container.mainContext.fetch(FetchDescriptor<PlanDay>()).first)
        #expect(day.name == "Push")
        #expect(day.plan?.name == "PPL")
        #expect(day.weekdaysRaw == nil)
        #expect(day.weekdays.isEmpty)
        #expect(day.plan?.hasFixedWeekdays == false)
    }

    @Test func migratesV6StoreToV7() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "gravity-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Gravity.store")

        do {
            let schema = Schema(versionedSchema: SchemaV6.self)
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let set = SchemaV6.SetEntry(order: 0)
            set.weight = 20
            set.reps = 10
            container.mainContext.insert(set)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: GravityMigrationPlan.self, configurations: [configuration])
        let set = try #require(try container.mainContext.fetch(FetchDescriptor<SetEntry>()).first)
        #expect(set.weight == 20)
        #expect(set.implementCount == nil)
        #expect(set.values.implementCount == nil)
    }
}

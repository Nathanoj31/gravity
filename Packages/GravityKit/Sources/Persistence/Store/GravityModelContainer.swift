import Foundation
import OSLog
import SwiftData

/// Erzeugt den SwiftData-Container mit Schema-Versionierung und optionalem iCloud-Sync.
public enum GravityModelContainer {
    public enum StorageMode: Sendable {
        /// Dauerhafte lokale Datenbank. Mit `cloudSync` synchronisiert SwiftData über die
        /// private CloudKit-Datenbank aus den Entitlements (DA-01, NF-01).
        case persistent(cloudSync: Bool)
        /// Nur im Arbeitsspeicher, für Tests und Previews.
        case inMemory
    }

    public static func make(_ mode: StorageMode) throws -> ModelContainer {
        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = switch mode {
        case .persistent(let cloudSync):
            ModelConfiguration(
                schema: schema,
                cloudKitDatabase: cloudSync ? .automatic : .none
            )
        case .inMemory:
            ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
        }
        return try ModelContainer(
            for: schema,
            migrationPlan: GravityMigrationPlan.self,
            configurations: [configuration]
        )
    }

    /// Öffnet die App-Datenbank.
    ///
    /// - Parameter cloudSync: iCloud-Sync versuchen. Braucht die iCloud-Capability und damit einen
    ///   bezahlten Apple-Developer-Account. Gelingt der Start mit iCloud nicht, läuft die App
    ///   mit derselben lokalen Datenbank weiter (NF-08).
    public static func makeForApp(cloudSync: Bool) throws -> (container: ModelContainer, isCloudSyncEnabled: Bool) {
        if cloudSync {
            do {
                let container = try make(.persistent(cloudSync: true))
                return (container, true)
            } catch {
                Logger.persistence.error(
                    "iCloud-Sync nicht verfügbar, nutze lokale Datenbank: \(String(describing: error), privacy: .public)"
                )
            }
        }
        let container = try make(.persistent(cloudSync: false))
        return (container, false)
    }
}

extension Logger {
    static let persistence = Logger(subsystem: "Gravity", category: "Persistence")
}

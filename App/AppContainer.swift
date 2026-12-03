import Foundation
import Persistence
import SettingsFeature
import SwiftData

/// Erzeugt Datenbank, Repositories und (ab M1) Services und steckt sie zusammen
/// (Dependency Injection, architecture.md Abschnitt 2.1).
///
/// Features kennen nur die Protokolle. Der Container reicht die konkreten
/// Implementierungen über den `RootView` an die Feature-Views weiter.
@MainActor
final class AppContainer {
    let modelContainer: ModelContainer
    let isCloudSyncEnabled: Bool

    let exercises: any ExerciseRepository
    let workouts: any WorkoutRepository
    let bodyMeasurements: any BodyMeasurementRepository

    init() {
        do {
            let result = try GravityModelContainer.makeForApp(cloudSync: Self.isCloudSyncConfigured)
            modelContainer = result.container
            isCloudSyncEnabled = result.isCloudSyncEnabled
        } catch {
            fatalError("Datenbank konnte nicht geöffnet werden: \(error)")
        }

        let context = modelContainer.mainContext
        exercises = SwiftDataExerciseRepository(context: context)
        workouts = SwiftDataWorkoutRepository(context: context)
        bodyMeasurements = SwiftDataBodyMeasurementRepository(context: context)
    }

    /// iCloud-Sync ist eingeschaltet, wenn `GRAVITY_ICLOUD = YES` in Config/Local.xcconfig steht.
    /// Standard ist aus, damit die App mit einem kostenlosen Personal Team signiert werden kann.
    #if ICLOUD_SYNC
    private static let isCloudSyncConfigured = true
    #else
    private static let isCloudSyncConfigured = false
    #endif

    var settingsInfo: SettingsInfo {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return SettingsInfo(appVersion: "\(version) (\(build))", isCloudSyncEnabled: isCloudSyncEnabled)
    }
}

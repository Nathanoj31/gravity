import DataTransfer
import Domain
import ExercisesFeature
import Foundation
import NotificationService
import Persistence
import SettingsFeature
import SwiftData
import SwiftUI
import WorkoutFeature
import WorkoutSession

/// Erzeugt Datenbank, Repositories und Services und steckt sie zusammen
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
    let session: WorkoutSessionController
    let backups: FileBackupManager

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
        let session = WorkoutSessionController(
            workouts: workouts,
            bodyMeasurements: bodyMeasurements,
            notifications: UserNotificationScheduler(),
            restStore: UserDefaultsRestTimerStore()
        )
        self.session = session

        backups = FileBackupManager(
            context: context,
            appVersion: Self.appVersion,
            isWorkoutActive: { session.isActive }
        )

        seedBuiltInExercisesIfNeeded()
        session.resume()
    }

    /// iCloud-Sync ist eingeschaltet, wenn `GRAVITY_ICLOUD = YES` in Config/Local.xcconfig steht.
    /// Standard ist aus, damit die App mit einem kostenlosen Personal Team signiert werden kann.
    #if ICLOUD_SYNC
    private static let isCloudSyncConfigured = true
    #else
    private static let isCloudSyncConfigured = false
    #endif

    var settingsInfo: SettingsInfo {
        SettingsInfo(appVersion: Self.appVersion, isCloudSyncEnabled: isCloudSyncEnabled)
    }

    private static var appVersion: String {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }

    /// Übungsauswahl aus dem ExercisesFeature für das WorkoutFeature.
    var exercisePicker: ExercisePickerProvider {
        ExercisePickerProvider { [exercises] onPick in
            AnyView(ExercisePickerView(repository: exercises, onPick: onPick))
        }
    }

    /// Editor für ein abgeschlossenes oder nachgetragenes Training (WO-21).
    func pastWorkoutEditor(for workout: Workout) -> WorkoutEditor {
        WorkoutEditor(workout: workout, mode: .past, workouts: workouts, bodyMeasurements: bodyMeasurements)
    }

    /// Legt die mitgelieferte Grundliste an (EX-02), einmal pro Katalog-Version.
    /// Archivierte Grundübungen bleiben archiviert, gelöschte kommen erst mit einer neuen Version wieder.
    private func seedBuiltInExercisesIfNeeded() {
        let key = "builtInExerciseCatalogVersion"
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: key) < BuiltInExerciseCatalog.version else { return }
        do {
            try exercises.seedBuiltInExercises(BuiltInExerciseCatalog.all)
            defaults.set(BuiltInExerciseCatalog.version, forKey: key)
        } catch {
            // Beim nächsten Start erneut versuchen; die App bleibt ohne Grundliste nutzbar.
        }
    }
}

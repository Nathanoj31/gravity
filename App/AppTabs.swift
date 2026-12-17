import BodyFeature
import DesignSystem
import HealthService
import HistoryFeature
import HomeFeature
import LiveActivityService
import PlansFeature
import SwiftUI
import WatchLink
import WorkoutFeature
import WorkoutSession

// Die Tab-Startseiten als eigene kleine Views.
//
// Warum: Ihre Eingaben sind nur `AppContainer` und `AppRouter` (Klassen). Zeichnet `RootView` neu
// (Tab-Wechsel, Sheet, Training startet), vergleicht SwiftUI diese Eingaben, findet sie unverändert und
// überspringt die Tab-Inhalte. Stünden die Feature-Views mit ihren Closures direkt im `RootView`, würden
// bei jedem Neuzeichnen alle vier Tabs samt Auswertungen neu gebaut.

struct HomeTab: View {
    let container: AppContainer
    let router: AppRouter

    var body: some View {
        HomeView(
            occupancy: container.occupancy,
            openingHours: container.openingHours,
            notifications: container.notifications,
            reminders: container.reminders,
            canStartReminder: AppRouter.canStartReminder,
            hasActiveWorkout: container.session.isActive,
            loadFitness: { await container.health.fitnessData(for: $0) },
            onAction: { action in
                switch action {
                case .logGtGSet, .startReminder(.gtg): container.gtg.logSet()
                case .undoGtGSet: container.gtg.undoLastSet()
                default: router.handle(action)
                }
            }
        )
    }
}

struct TrainingTab: View {
    let container: AppContainer
    let router: AppRouter

    var body: some View {
        TrainingView(
            hasActiveWorkout: container.session.isActive,
            repository: container.plans,
            exerciseRepository: container.exercises,
            library: container.exerciseLibrary
        ) { router.handle($0) }
    }
}

struct HistoryTab: View {
    let container: AppContainer
    let router: AppRouter

    var body: some View {
        HistoryView(repository: container.workouts) { action in
            if case .workout(let detail) = action {
                container.handle(detail, router: router)
            } else {
                router.handle(action)
            }
        }
    }
}

struct BodyTab: View {
    let container: AppContainer

    var body: some View {
        BodyView(measurements: container.bodyMeasurements, painNotes: container.painNotes) {
            container.syncHealth()
        }
    }
}

/// Hält Live Activity und Pausen-Haptik aktuell.
///
/// Liegt bewusst nicht im `RootView`: Der Stand der Live Activity liest alle Sätze und den Puls.
/// Im `RootView` würde jeder neue Pulswert und jeder Tipp im Training die ganze App neu zeichnen.
struct WorkoutObservers: View {
    let container: AppContainer

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .gravityHaptic(.restFinished, trigger: container.session.restFinishedCount)
            // Live Activity nur bei Zustandswechseln aktualisieren (SY-01, SY-02).
            .onChange(
                of: WorkoutActivityMapper.snapshot(
                    for: container.session,
                    heartRate: container.heartRate.latest,
                    activeEnergy: container.heartRate.activeEnergy
                ),
                initial: true
            ) { _, snapshot in
                container.liveActivity.sync(snapshot)
            }
            // Apple Watch: gleicher Anlass, eigener Stand mit Satz-ID und Gerätegewichten.
            .onChange(of: WatchStateMapper.state(for: container.session), initial: true) { old, state in
                if old.isActive != state.isActive, state.isActive {
                    container.watch.launchWatchApp()
                }
                container.watch.send(state)
            }
    }
}

extension AppContainer {
    /// Gleicht mit Apple Health ab, falls eingeschaltet (DA-02, DA-03). Ohne Freigabe passiert nichts.
    func syncHealth() {
        Task { await health.sync() }
    }

    /// Vorlagen speichert der Container, alles andere setzt der Router um.
    func handle(_ action: WorkoutDetailAction, router: AppRouter) {
        if case .saveTemplate(let workout, let name) = action {
            saveTemplate(from: workout, named: name)
        } else {
            router.handle(action)
        }
    }
}

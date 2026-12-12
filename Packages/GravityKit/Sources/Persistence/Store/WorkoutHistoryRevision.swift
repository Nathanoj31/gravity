import Foundation
import Observation
import SwiftData

/// Zählt Änderungen am abgeschlossenen Trainingsverlauf mit, damit teure Auswertungen
/// zwischengespeichert werden können (siehe `AnalyticsCache` im Analytics-Modul).
///
/// Hört auf jedes Speichern des beobachteten `ModelContext`. Speichervorgänge, die nur das gerade
/// laufende Training betreffen (Satz abhaken, Gewicht tippen), zählen **nicht**: Sie ändern keine
/// Auswertung, passieren im Gym aber im Sekundentakt. Alles andere (nachgetragene Trainings,
/// Health-Import, Übungen ändern, Backup einspielen, Training beenden) erhöht `value`.
///
/// `value` ist beobachtbar: Ansichten, die eine zwischengespeicherte Auswertung lesen, zeichnen neu,
/// sobald sich der Verlauf ändert.
@MainActor
@Observable
public final class WorkoutHistoryRevision {
    public static let shared = WorkoutHistoryRevision()

    /// Steigt bei jeder Änderung, die Auswertungen betreffen kann.
    public private(set) var value = 0

    /// Solange an, zählen Speichervorgänge nicht sofort (siehe `holdChanges(for:)`).
    @ObservationIgnored public private(set) var isHolding = false
    @ObservationIgnored private var holdTask: Task<Void, Never>?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    public init() {}

    /// Beobachtet den Haupt-Kontext der App. Ohne Aufruf (Previews, Tests) bleibt `value` bei 0,
    /// und Auswertungen ändern sich nur mit der Liste der Trainings.
    public func observe(_ context: ModelContext) {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        self.context = context
        observer = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: context,
            queue: .main
        ) { [weak self] notification in
            let info = notification.userInfo ?? [:]
            let changed = Self.identifiers(in: info, for: [.insertedIdentifiers, .updatedIdentifiers])
            let deleted = Self.identifiers(in: info, for: [.deletedIdentifiers])
            let invalidatedAll = info[ModelContext.NotificationKey.invalidatedAllIdentifiers.rawValue] != nil
            MainActor.assumeIsolated {
                self?.handleSave(changed: changed, deleted: deleted, invalidatedAll: invalidatedAll)
            }
        }
    }

    /// Fasst schnelle Änderungen zu einer zusammen, z. B. mehrere GtG-Tipps hintereinander. Bis `duration` nach
    /// dem letzten Aufruf liefern Auswertungen ihren letzten Stand (`AnalyticsCache`), danach wird einmal neu
    /// gerechnet. Sonst rechnet jeder Tipp alle Auswertungen aller Tabs neu durch und die App ruckelt.
    public func holdChanges(for duration: Duration = .seconds(2)) {
        isHolding = true
        holdTask?.cancel()
        // Frist ab jetzt, nicht ab Start der Task: Die startet erst, wenn der Main Actor frei ist.
        let deadline = ContinuousClock.now + duration
        holdTask = Task { [weak self] in
            try? await Task.sleep(until: deadline, clock: .continuous)
            guard !Task.isCancelled else { return }
            self?.releaseHold()
        }
    }

    private func releaseHold() {
        holdTask = nil
        isHolding = false
        value += 1
    }

    /// Erzwingt neue Auswertungen, z. B. nach einem Import über einen anderen Kontext.
    public func invalidate() {
        value += 1
    }

    private func handleSave(changed: [PersistentIdentifier], deleted: [PersistentIdentifier], invalidatedAll: Bool) {
        guard invalidatedAll || !deleted.isEmpty || !changed.allSatisfy(belongsToRunningWorkout) else { return }
        // Während `holdChanges` zählt das Ende der Pause.
        guard !isHolding else { return }
        // Gelöschte Objekte lassen sich nicht mehr nachschlagen: im Zweifel neu rechnen.
        value += 1
    }

    /// Ob das Objekt Teil eines Trainings ist, das noch läuft (kein `endedAt`).
    private func belongsToRunningWorkout(_ id: PersistentIdentifier) -> Bool {
        guard let context else { return false }
        switch id.entityName {
        case String(describing: Workout.self):
            let workout: Workout? = context.registeredModel(for: id)
            return workout.map { $0.endedAt == nil } ?? false
        case String(describing: WorkoutExercise.self):
            let entry: WorkoutExercise? = context.registeredModel(for: id)
            return entry?.workout.map { $0.endedAt == nil } ?? false
        case String(describing: SetEntry.self):
            let set: SetEntry? = context.registeredModel(for: id)
            return set?.workoutExercise?.workout.map { $0.endedAt == nil } ?? false
        default:
            return false
        }
    }

    nonisolated private static func identifiers(
        in info: [AnyHashable: Any],
        for keys: [ModelContext.NotificationKey]
    ) -> [PersistentIdentifier] {
        keys.flatMap { info[$0.rawValue] as? [PersistentIdentifier] ?? [] }
    }
}

import Foundation
import Persistence
import SwiftData

/// Merkt sich teure Auswertungen, bis sich der Trainingsverlauf ändert.
///
/// Ohne Zwischenspeicher rechnet jede Ansicht bei jedem Neuzeichnen alle Trainings neu durch
/// (Bestleistungen, Muskelvolumen, Summen). Im Gym passiert das nach jedem Tipp, weil jede
/// gespeicherte Änderung die `@Query`s aller Tabs auslöst. Der Cache rechnet nur neu, wenn
/// - sich die Liste der Trainings ändert (neu, gelöscht, beendet, verschoben) oder
/// - `WorkoutHistoryRevision` eine Änderung am abgeschlossenen Verlauf meldet.
///
/// Gespeichert wird je Art (`key`) und Trainingsliste, damit z. B. Verlauf und „letzte 8 Tage“
/// sich nicht gegenseitig verdrängen.
@MainActor
public final class AnalyticsCache {
    public static let shared = AnalyticsCache(revision: .shared)

    private struct Entry {
        let fingerprint: Fingerprint
        let value: Any
    }

    private struct Fingerprint: Equatable {
        let revision: Int
        let count: Int
        let hash: Int
        /// Nur die IDs der Trainings: dieselbe Liste, auch wenn sich Zeiten geändert haben.
        let identity: Int
    }

    private let revision: WorkoutHistoryRevision
    private var entries: [String: [Entry]] = [:]
    /// Wenige Varianten je Art reichen (z. B. alle Trainings, letzte Woche).
    private let entriesPerKey = 4

    public init(revision: WorkoutHistoryRevision) {
        self.revision = revision
    }

    /// Liefert den gemerkten Wert oder rechnet ihn mit `make` neu.
    ///
    /// - Parameters:
    ///   - key: Art der Auswertung, z. B. `"analytics"` oder `"history"`. Ein Schlüssel = ein Ergebnistyp.
    ///   - workouts: Eingabe der Auswertung. Reihenfolge und Inhalt bestimmen den Fingerabdruck.
    public func value<Value>(_ key: String, for workouts: [Workout], make: ([Workout]) -> Value) -> Value {
        let fingerprint = Self.fingerprint(of: workouts, revision: revision.value)
        if let hit = entries[key]?.first(where: { $0.fingerprint == fingerprint }), let value = hit.value as? Value {
            return value
        }
        // Kurze Pause nach schnellen Änderungen (GtG-Tipps): letzter Stand derselben Trainingsliste reicht,
        // neu gerechnet wird einmal am Ende der Pause.
        if revision.isHolding,
           let recent = entries[key]?.first(where: { $0.fingerprint.identity == fingerprint.identity }),
           let value = recent.value as? Value {
            return value
        }
        let value = make(workouts)
        var list = entries[key, default: []]
        list.insert(Entry(fingerprint: fingerprint, value: value), at: 0)
        entries[key] = Array(list.prefix(entriesPerKey))
        return value
    }

    /// Vergisst alles, z. B. nach dem Einspielen eines Backups.
    public func removeAll() {
        entries.removeAll()
    }

    /// Billig: liest nur ID, Start und Ende jedes Trainings, keine Übungen oder Sätze.
    private static func fingerprint(of workouts: [Workout], revision: Int) -> Fingerprint {
        var hasher = Hasher()
        var identity = Hasher()
        for workout in workouts {
            hasher.combine(workout.persistentModelID)
            hasher.combine(workout.startedAt)
            hasher.combine(workout.endedAt)
            identity.combine(workout.persistentModelID)
        }
        return Fingerprint(revision: revision, count: workouts.count, hash: hasher.finalize(), identity: identity.finalize())
    }
}

public extension WorkoutAnalytics {
    /// Auswertung aus dem gemeinsamen Cache. Ansichten nutzen das statt `init(workouts:)`,
    /// damit sie beim Neuzeichnen nicht alle Trainings neu durchrechnen.
    static func cached(_ workouts: [Workout], cache: AnalyticsCache = .shared) -> WorkoutAnalytics {
        cache.value("analytics", for: workouts) { WorkoutAnalytics(workouts: $0) }
    }
}

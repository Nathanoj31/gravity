import Domain
import Foundation
import Persistence
import ProgressionEngine

// Was man am Gerät vor dem Satz einstellt: Sitz, Lehne und Co. (EX-12) und die Scheiben (WO-05).

/// Der Satz, der nach der Pause dran ist, mit allem, was man in der Pause schon vorbereiten kann.
public struct UpcomingSet {
    public let entry: WorkoutExercise
    public let position: SetPosition
    /// Werte des Satzes bzw. Platzhalter (letztes Mal, Tagesziel, Plan).
    public let values: SetValues?
    public let machineSettings: MachineSettings
    /// Scheiben pro Seite bei Langhantel und plate-loaded Geräten.
    public let plates: PlateLoad?
    /// `true`, wenn nach der Pause eine andere Übung kommt als die gerade abgehakte.
    public let isNewExercise: Bool
}

public extension WorkoutEditor {
    /// Geräte-Einstellungen der Übung auf dem gewählten Gerät.
    func machineSettings(for entry: WorkoutExercise) -> MachineSettings {
        entry.exercise?.machineSettings(for: entry.variant) ?? MachineSettings()
    }

    /// Speichert die Einstellungen am gewählten Gerät bzw. ohne Gerät an der Übung.
    func setMachineSettings(_ settings: MachineSettings, for entry: WorkoutExercise) {
        guard let exercise = entry.exercise else { return }
        perform {
            exercise.setMachineSettings(settings, for: entry.variant)
            try workouts.save()
        }
    }

    /// Scheiben pro Seite für ein Gewicht; `nil` ohne Scheiben (Maschine, Kurzhantel) oder ohne Gewicht.
    func plateLoad(for entry: WorkoutExercise, weight: Double?) -> PlateLoad? {
        guard let weight, weight > 0, let calculator = plateCalculator(for: entry) else { return nil }
        let load = calculator.load(for: weight)
        return load.platesPerSide.isEmpty ? nil : load
    }

    /// Was nach der laufenden Pause dran ist, auch im Supersatz.
    func upcomingSet() -> UpcomingSet? {
        guard let target = nextSetAfterCompletion(),
              let entry = exercises.first(where: { $0.id == target.entryID }) else { return nil }
        let values = nextValues(in: entry)
        return UpcomingSet(
            entry: entry,
            position: setPosition(in: entry),
            values: values,
            machineSettings: machineSettings(for: entry),
            plates: plateLoad(for: entry, weight: values?.weight),
            isNewExercise: lastCompletedEntryID != entry.id
        )
    }
}

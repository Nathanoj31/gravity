import Domain
import Foundation
import Persistence
import SwiftData

/// CSV-Export für Tabellenprogramme (DA-08). Das JSON-Backup bleibt die vollständige Sicherung;
/// die CSV-Dateien sind zum Auswerten gedacht und lassen sich nicht wieder einlesen.
enum CSVExport {
    /// Alle abgehakten Sätze abgeschlossener Trainings, ein Satz pro Zeile.
    @MainActor
    static func sets(in context: ModelContext) throws -> CSVTable {
        var table = CSVTable(header: [
            "Datum", "Start", "Training", "Übung", "Gerät", "Satz", "Satztyp", "Seite", "Partner",
            "Gewicht (kg)", "Wdh.", "RIR", "Zusatzgewicht (kg)", "Unterstützung (kg)", "Körpergewicht (kg)",
            "Dauer (s)", "Distanz (m)", "Steigung (%)", "Geschwindigkeit (km/h)", "Watt", "Stufe",
        ])
        let workouts = try context.fetch(GravityQueries.finishedWorkouts).reversed()
        for workout in workouts {
            for entry in workout.orderedExercises {
                let sets = (entry.sets ?? [])
                    .filter(\.isCompleted)
                    .sorted { ($0.order, $0.sideRaw) < ($1.order, $1.sideRaw) }
                for set in sets {
                    table.append(row(for: set, in: entry, of: workout))
                }
            }
        }
        return table
    }

    /// Alle Körperwerte, ältester zuerst.
    @MainActor
    static func bodyMeasurements(in context: ModelContext) throws -> CSVTable {
        var table = CSVTable(header: ["Datum", "Uhrzeit", "Wert", "Messung", "Einheit"])
        let descriptor = FetchDescriptor<BodyMeasurement>(sortBy: [SortDescriptor(\.date)])
        for measurement in try context.fetch(descriptor) {
            let kind = measurement.kind
            table.append([
                CSVField.day(measurement.date),
                CSVField.time(measurement.date),
                CSVField.number(measurement.value),
                kind == .custom ? (measurement.customName ?? kind.displayName) : kind.displayName,
                unitSymbol(kind.unit),
            ])
        }
        return table
    }

    @MainActor
    private static func row(for set: SetEntry, in entry: WorkoutExercise, of workout: Workout) -> [String] {
        [
            CSVField.day(workout.startedAt),
            CSVField.time(workout.startedAt),
            workout.displayTitle,
            entry.exercise?.name ?? "",
            entry.variant?.name ?? "",
            String(set.order + 1),
            set.type.displayName,
            set.side == .both ? "" : set.side.displayName,
            set.participant == .partner ? (workout.partnerName ?? "Partner") : "",
            CSVField.number(set.weight),
            CSVField.number(set.reps),
            CSVField.number(set.rir),
            CSVField.number(set.addedWeight),
            CSVField.number(set.assistWeight),
            CSVField.number(set.bodyweightSnapshot),
            CSVField.number(set.durationSeconds),
            CSVField.number(set.distanceMeters),
            CSVField.number(set.incline),
            CSVField.number(set.speedMetersPerSecond.map { $0 * 3.6 }),
            CSVField.number(set.watts),
            CSVField.number(set.level),
        ]
    }

    private static func unitSymbol(_ unit: BodyMeasurementUnit) -> String {
        switch unit {
        case .kilograms: "kg"
        case .percent: "%"
        case .centimeters: "cm"
        }
    }
}

import Domain
import Foundation
import SwiftData

/// In-Memory-Datenbank mit Beispieldaten für SwiftUI-Previews (architecture.md, Abschnitt 7).
@MainActor
public enum PreviewData {
    public static func makeContainer() -> ModelContainer {
        do {
            let container = try GravityModelContainer.make(.inMemory)
            insertSamples(into: container.mainContext)
            try container.mainContext.save()
            return container
        } catch {
            fatalError("Preview-Datenbank konnte nicht erstellt werden: \(error)")
        }
    }

    private static func insertSamples(into context: ModelContext) {
        let bench = Exercise(name: "Bankdrücken", kind: .weightReps, equipment: .barbell)
        bench.isFavorite = true
        bench.repRange = RepRange(lower: 6, upper: 10)
        context.insert(bench)
        bench.muscleTargets = [
            MuscleTarget(muscle: .chest, role: .primary),
            MuscleTarget(muscle: .triceps, role: .secondary),
            MuscleTarget(muscle: .frontDelts, role: .secondary),
        ]

        let dips = Exercise(name: "Dips", kind: .weightedBodyweight, equipment: .bodyweight)
        context.insert(dips)

        let calendar = Calendar.current
        for dayOffset in stride(from: 28, through: 0, by: -4) {
            let date = calendar.date(byAdding: .day, value: -dayOffset, to: .now) ?? .now
            context.insert(BodyMeasurement(kind: .bodyWeight, value: 82 - Double(dayOffset) * 0.03, date: date))
        }

        let workout = Workout(startedAt: calendar.date(byAdding: .hour, value: -26, to: .now) ?? .now)
        workout.endedAt = calendar.date(byAdding: .hour, value: -25, to: .now)
        context.insert(workout)

        let entry = WorkoutExercise(order: 0)
        context.insert(entry)
        entry.exercise = bench
        workout.exercises = [entry]

        entry.sets = (0..<3).map { index in
            let set = SetEntry(order: index)
            set.weight = 80
            set.reps = 8 - index
            set.rir = 2
            set.completedAt = workout.startedAt.addingTimeInterval(Double(index) * 180)
            return set
        }
    }
}

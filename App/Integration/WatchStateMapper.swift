import DesignSystem
import Domain
import Foundation
import Persistence
import WatchLink
import WorkoutSession

/// Übersetzt das laufende Training in den Stand für die Apple Watch (WA-01 bis WA-04).
@MainActor
enum WatchStateMapper {
    static func state(for session: WorkoutSessionController) -> WatchWorkoutState {
        guard let editor = session.editor else { return .inactive }
        let workout = editor.workout
        // Im Supersatz ist die nächste Übung der Gruppe dran, sonst die aktuelle Übung.
        let target = editor.nextSetAfterCompletion()
        let entry = editor.exercises.first { $0.id == target?.entryID } ?? editor.currentExercise
        let timer = session.restTimer
        let unit = GravityUnits.weight
        return WatchWorkoutState(
            isActive: true,
            title: workout.title.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Training"),
            startedAt: workout.startedAt,
            current: entry.flatMap { currentSet(of: $0, in: editor) },
            restStartedAt: timer?.startedAt,
            restEndsAt: timer?.endsAt,
            nextExerciseName: editor.upcomingExercise(after: entry)?.exercise?.name,
            lockerNumber: workout.lockerNumber,
            weightUnit: unit.symbol,
            weightUnitFactor: unit.perKilogram,
            exercises: editor.exercises.map { item in
                let groups = item.setGroups
                return WatchWorkoutState.ExerciseItem(
                    id: item.id,
                    name: item.exercise?.name ?? String(localized: "Übung"),
                    doneSets: groups.count(where: \.isCompleted),
                    totalSets: groups.count
                )
            },
            currentExerciseID: entry?.id
        )
    }

    /// Der nächste offene Satz einer Übung mit Werten bzw. Platzhaltern.
    private static func currentSet(of entry: WorkoutExercise, in editor: WorkoutEditor) -> WatchWorkoutState.CurrentSet? {
        guard let group = editor.nextOpenGroup(in: entry), let set = group.userSets.first else { return nil }
        let kind = entry.exercise?.kind ?? .weightReps
        let values = editor.nextValues(in: entry) ?? set.values
        let hasLoad = kind == .weightReps || kind == .weightedBodyweight || kind == .assistedBodyweight
        let prefix = switch kind {
        case .weightedBodyweight: "+"
        case .assistedBodyweight: "−"
        default: ""
        }
        return WatchWorkoutState.CurrentSet(
            setID: set.id,
            exerciseName: entry.exercise?.name ?? String(localized: "Übung"),
            label: editor.setPosition(in: entry).label,
            load: values.load(for: kind),
            loadPrefix: prefix,
            reps: values.reps,
            hasLoad: hasLoad,
            weights: editor.availableWeights(for: entry)
        )
    }
}

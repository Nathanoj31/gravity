import DesignSystem
import Domain
import Foundation
import LiveActivityService
import Persistence
import WorkoutSession

/// Übersetzt das laufende Training in den Stand der Live Activity (SY-01, SY-02, WO-02).
@MainActor
enum WorkoutActivityMapper {
    static func snapshot(for session: WorkoutSessionController) -> WorkoutActivitySnapshot? {
        guard let editor = session.editor else { return nil }
        let workout = editor.workout
        let entry = editor.currentExercise
        let groups = entry?.setGroups ?? []
        let working = groups.filter { $0.type != .warmup }
        let nextGroup = groups.first { !$0.isCompleted }
        let completed = editor.exercises.reduce(0) { total, exercise in
            total + exercise.setGroups.filter(\.isCompleted).count
        }

        let setLabel: String
        if let nextGroup, let index = working.firstIndex(where: { $0.order == nextGroup.order }) {
            setLabel = String(localized: "Satz \(index + 1) von \(working.count)")
        } else if nextGroup?.type == .warmup {
            setLabel = String(localized: "Aufwärmen")
        } else if entry == nil {
            setLabel = String(localized: "Übung hinzufügen")
        } else {
            setLabel = String(localized: "Alle Sätze erledigt")
        }

        var nextSet: String?
        if let entry, let set = nextGroup?.sets.first {
            let kind = entry.exercise?.kind ?? .weightReps
            let values: SetValues? = set.values.isEmpty(for: kind) ? editor.placeholder(for: set, in: entry) : set.values
            nextSet = values.map { SetValuesFormat.describe($0, kind: kind, includesRIR: false) }
        }

        let timer = session.restTimer
        let state = WorkoutActivityAttributes.ContentState(
            exerciseName: entry?.exercise?.name ?? String(localized: "Training"),
            setLabel: setLabel,
            nextSet: nextSet,
            restStartedAt: timer?.startedAt,
            restEndsAt: timer?.endsAt,
            completedSets: completed,
            lockerNumber: workout.lockerNumber
        )
        let title = workout.title.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Training")
        return WorkoutActivitySnapshot(title: title, startedAt: workout.startedAt, state: state)
    }
}

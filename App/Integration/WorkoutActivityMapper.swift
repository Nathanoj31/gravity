import DesignSystem
import Domain
import Foundation
import HealthService
import LiveActivityService
import Persistence
import WorkoutSession

/// Übersetzt das laufende Training in den Stand der Live Activity (SY-01, SY-02, WO-02).
@MainActor
enum WorkoutActivityMapper {
    static func snapshot(
        for session: WorkoutSessionController,
        heartRate: HeartRateReading? = nil,
        activeEnergy: Double? = nil
    ) -> WorkoutActivitySnapshot? {
        guard let editor = session.editor else { return nil }
        let workout = editor.workout
        let exercises = editor.exercises
        let entry = editor.currentExercise
        let groups = entry?.setGroups ?? []
        let allGroups = exercises.flatMap(\.setGroups)
        let following = editor.upcomingExercise(after: entry)

        let timer = session.restTimer
        let state = WorkoutActivityAttributes.ContentState(
            exerciseName: entry?.exercise?.name ?? String(localized: "Training"),
            setLabel: editor.setPosition(in: entry).label,
            nextSet: nextValues(of: entry, in: editor),
            restStartedAt: timer?.startedAt,
            restEndsAt: timer?.endsAt,
            completedSets: allGroups.count(where: \.isCompleted),
            totalSets: allGroups.count,
            exerciseSetsDone: groups.count(where: \.isCompleted),
            exerciseSetsTotal: groups.count,
            nextExerciseName: following?.exercise?.name,
            nextExerciseSet: nextValues(of: following, in: editor),
            heartRate: heartRate.flatMap { $0.isFresh() ? $0.beatsPerMinute : nil },
            // Auf 5 kcal gerundet, damit die Live Activity nicht bei jeder Kalorie neu zeichnet.
            activeEnergy: activeEnergy.map { Int(($0 / 5).rounded(.down)) * 5 },
            lockerNumber: workout.lockerNumber
        )
        let title = workout.title.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Training")
        return WorkoutActivitySnapshot(title: title, startedAt: workout.startedAt, state: state)
    }

    /// Werte des nächsten offenen Satzes einer Übung als Text, z. B. „80 kg × 8“.
    private static func nextValues(of entry: WorkoutExercise?, in editor: WorkoutEditor) -> String? {
        guard let entry, let values = editor.nextValues(in: entry) else { return nil }
        return SetValuesFormat.describe(values, kind: entry.exercise?.kind ?? .weightReps, includesRIR: false)
    }
}

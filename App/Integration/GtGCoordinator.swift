import Domain
import Foundation
import LiveActivityService
import Persistence
import WatchLink
import WorkoutSession

/// Verdrahtet GtG („+1 Satz“) in der App: Home-Kachel, Homescreen-Widgets, Live Activity und Watch zählen über
/// denselben `GtGLogger`. Nach jeder Änderung bekommen alle Anzeigen den neuen Tagesstand.
@MainActor
final class GtGCoordinator {
    let logger: GtGLogger
    private let shared = GtGSharedStore()
    private let activity = GtGActivityController()
    private let watch: WatchConnector
    private let isWorkoutActive: @MainActor () -> Bool

    /// Wird nach jedem gezählten Satz aufgerufen, z. B. damit die Erinnerungen die heutige GtG-Erinnerung streichen
    /// (`ReminderActivityLogging.activityLogged(.gtg, at:)`).
    var onSetLogged: (@MainActor (Date) -> Void)?
    /// Wird nach jedem zurückgenommenen Satz aufgerufen, damit der GtG-Termin in „Dein Tag“ wieder offen ist.
    var onSetUndone: (@MainActor (Date) -> Void)?
    /// Geplante GtG-Zeiten eines Tages für die Tageslinie. Liefern die Erinnerungen; bis dahin Jonathans
    /// Standard 10, 13, 16 und 19 Uhr.
    var plannedTimes: @MainActor (Date) -> [Date] = { day in
        [10, 13, 16, 19].compactMap { Calendar.current.date(bySettingHour: $0, minute: 0, second: 0, of: day) }
    }

    init(logger: GtGLogger, watch: WatchConnector, isWorkoutActive: @escaping @MainActor () -> Bool) {
        self.logger = logger
        self.watch = watch
        self.isWorkoutActive = isWorkoutActive
    }

    // MARK: Zählen

    /// „+1“ aus der App, z. B. von der Home-Kachel.
    func logSet() {
        Task { await handle(.logSet(date: .now)) }
    }

    func undoLastSet() {
        Task { await handle(.undoLastSet(date: .now)) }
    }

    /// Befehl aus Widget, Live Activity oder Watch. Wartet, bis die Live Activity den neuen Stand hat,
    /// damit iOS die App im Hintergrund nicht vorher anhält.
    func handle(_ command: GtGCommand) async {
        // Auswertungen erst nach den Tipps neu rechnen, nicht bei jedem einzelnen.
        WorkoutHistoryRevision.shared.holdChanges()
        switch command {
        case .logSet(let date):
            guard (try? logger.logSet(at: date)) != nil else { break }
            onSetLogged?(date)
        case .undoLastSet(let date):
            undo(on: date)
        }
        await refresh(allowsStart: true)
    }

    /// GtG-Befehle der Watch; beim Start fragt sie den aktuellen Stand an.
    func handle(watch command: WatchCommand) async {
        switch command {
        case .logGtGSet(let date): await handle(.logSet(date: date))
        case .undoGtGSet(let date): await handle(.undoLastSet(date: date))
        case .requestState: await refresh()
        default: break
        }
    }

    /// Übernimmt Tipps, die ohne laufende App angekommen sind (Warteschlange in der App Group).
    func importPendingTaps() async {
        let taps = shared.takePending()
        guard !taps.isEmpty else { return }
        WorkoutHistoryRevision.shared.holdChanges()
        for tap in taps.sorted(by: { $0.date < $1.date }) {
            if tap.delta > 0 {
                if (try? logger.logSet(at: tap.date)) != nil { onSetLogged?(tap.date) }
            } else {
                undo(on: tap.date)
            }
        }
        await refresh(allowsStart: false)
    }

    /// Nimmt den letzten Satz des Tages zurück und meldet es nur, wenn es wirklich einen gab.
    private func undo(on date: Date) {
        let before = logger.progress(on: date).done
        guard before > 0, let after = try? logger.undoLastSet(on: date), after.done < before else { return }
        onSetUndone?(date)
    }

    // MARK: Anzeigen

    /// Schreibt den Tagesstand für Widgets, Watch und Live Activity. Die Live Activity erscheint nur kurz nach einem
    /// Tipp (`allowsStart`), nur mit Schalter in den GtG-Einstellungen und nicht während eines Gym-Trainings,
    /// das schon seine eigene zeigt.
    func refresh(allowsStart: Bool = false) async {
        let state = dayState()
        shared.save(state)
        watch.send(WatchGtGState(
            isEnabled: state.isEnabled,
            exerciseName: state.exerciseName,
            target: state.target,
            repsPerSet: state.repsPerSet,
            day: state.day,
            done: state.done
        ))
        await activity.sync(
            state,
            showsActivity: logger.settings.showsLiveActivity,
            didTap: allowsStart && !isWorkoutActive()
        )
    }

    private func dayState(now: Date = .now) -> GtGDayState {
        let settings = logger.settings
        let progress = logger.progress(on: now)
        return GtGDayState(
            isEnabled: settings.isEnabled,
            exerciseName: settings.exerciseName,
            target: settings.setsPerDay,
            repsPerSet: settings.repsPerSet,
            day: Calendar.current.startOfDay(for: now),
            setTimes: progress.setTimes,
            totalReps: progress.totalReps,
            plannedTimes: plannedTimes(now)
        )
    }
}

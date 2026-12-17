import Domain
import Foundation
import Observation
import WatchKit
import WatchLink

/// Zustand der Watch-App: Stand vom iPhone plus lokale Änderungen per Digital Crown, bis der Satz abgehakt ist.
@MainActor
@Observable
final class WatchWorkoutModel {
    /// Welcher Wert gerade mit der Digital Crown geändert wird.
    enum Field {
        case load
        case reps
    }

    static let shared = WatchWorkoutModel()

    private(set) var state: WatchWorkoutState = .inactive
    /// Satz, zu dem die lokalen Änderungen gehören. Wechselt der Satz, gelten wieder die Werte vom iPhone.
    private var editedSetID: UUID?
    private var editedLoad: Double?
    private var editedReps: Int?
    var focus: Field = .reps
    private(set) var heartRate: Int?
    /// Aktive kcal im laufenden Training, gemessen auf der Watch.
    private(set) var activeEnergy: Double?
    /// Zuletzt ans iPhone geschickter kcal-Wert; geschickt wird erst ab 5 kcal Unterschied.
    @ObservationIgnored private var sentEnergy: Double = 0
    /// Zählt Haken für die Bestätigungs-Animation.
    private(set) var completedCount = 0
    /// GtG-Stand vom iPhone; `nil`, bis das iPhone ihn einmal geschickt hat.
    private(set) var gtg: WatchGtGState?
    /// Eigene Tipps, die das iPhone noch nicht bestätigt hat (z. B. weil es gerade nicht erreichbar ist).
    private var gtgPendingDelta = 0
    /// Überblick ohne Training vom iPhone; beim Start der zuletzt gespeicherte.
    private(set) var dashboard: WatchDashboard?
    /// Seite, die ein Tipp auf eine Komplikation öffnen soll.
    var requestedPage: WatchPage?
    /// Start-Knopf gedrückt, das iPhone hat das Training noch nicht gemeldet.
    private(set) var isStartingWorkout = false

    @ObservationIgnored private let connector = WatchConnector()
    @ObservationIgnored private let heartRateSession = HeartRateSession()
    @ObservationIgnored private var restAlarm: Task<Void, Never>?
    @ObservationIgnored private var startTimeout: Task<Void, Never>?
    @ObservationIgnored private let dashboardStore = WatchDashboardStore()

    private init() {
        connector.onState = { [weak self] state in
            self?.apply(state)
        }
        connector.onGtGState = { [weak self] gtg in
            self?.gtg = gtg
            self?.gtgPendingDelta = 0
            self?.dashboardStore.save(gtg)
        }
        dashboard = dashboardStore.load()
        connector.onDashboard = { [weak self] dashboard in
            self?.dashboard = dashboard
            self?.dashboardStore.save(dashboard)
        }
        heartRateSession.onReading = { [weak self] beatsPerMinute, date in
            self?.heartRate = beatsPerMinute
            self?.connector.send(.heartRate(beatsPerMinute: beatsPerMinute, date: date))
        }
        heartRateSession.onEnergy = { [weak self] kilocalories in
            self?.receiveEnergy(kilocalories)
        }
        connector.activate()
    }

    // MARK: Anzeige

    var current: WatchWorkoutState.CurrentSet? {
        state.current
    }

    /// Gewicht in kg mit lokaler Änderung.
    var load: Double? {
        guard let current else { return nil }
        return editedSetID == current.setID ? (editedLoad ?? current.load) : current.load
    }

    var reps: Int? {
        guard let current else { return nil }
        return editedSetID == current.setID ? (editedReps ?? current.reps) : current.reps
    }

    func formattedLoad() -> String {
        guard let load else { return "–" }
        let value = load * state.weightUnitFactor
        return value.formatted(.number.precision(.fractionLength(0...2)))
    }

    // MARK: Aktionen

    /// Digital Crown: `steps` Stufen weiter. Gewichte springen nur auf Stufen des Geräts.
    func step(_ steps: Int) {
        guard let current, steps != 0 else { return }
        beginEditing(current)
        switch focus {
        case .load where current.hasLoad:
            editedLoad = current.weights.stepped(from: load, by: steps)
        case .load, .reps:
            editedReps = max((reps ?? 0) + steps, 0)
        }
    }

    func complete() {
        guard let current else { return }
        connector.send(.completeSet(setID: current.setID, load: current.hasLoad ? load : nil, reps: reps))
        completedCount += 1
        WKInterfaceDevice.current().play(.success)
    }

    /// Diese Übung als Nächstes machen (Übungsliste auf der Übersichtsseite).
    func startExercise(_ id: UUID) {
        guard id != state.currentExerciseID else { return }
        connector.send(.startExercise(id: id))
        WKInterfaceDevice.current().play(.click)
    }

    func skipRest() {
        connector.send(.skipRest)
    }

    func extendRest() {
        connector.send(.extendRest)
    }

    // MARK: GtG

    /// Heute gezählte GtG-Sätze, mit eigenen Tipps, die noch unterwegs sind.
    var gtgDone: Int {
        max(0, (gtg?.done(at: .now) ?? 0) + gtgPendingDelta)
    }

    func logGtGSet() {
        connector.send(.logGtGSet(date: .now))
        gtgPendingDelta += 1
        WKInterfaceDevice.current().play(gtgDone >= (gtg?.target ?? .max) ? .success : .click)
    }

    func undoGtGSet() {
        guard gtgDone > 0 else { return }
        connector.send(.undoGtGSet(date: .now))
        gtgPendingDelta -= 1
        WKInterfaceDevice.current().play(.directionDown)
    }

    // MARK: Ohne Training

    /// Startet das Training mit diesem Plan-Tag auf dem iPhone. Kommt nach 15 s kein Training, geht der Knopf wieder.
    func startWorkout(planDayID: UUID) {
        connector.send(.startPlanDay(id: planDayID))
        isStartingWorkout = true
        WKInterfaceDevice.current().play(.start)
        startTimeout?.cancel()
        startTimeout = Task {
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            isStartingWorkout = false
        }
    }

    /// Fragt beim iPhone einen frischen Stand an, z. B. wenn die App wieder sichtbar wird.
    func requestRefresh() {
        connector.send(.requestState)
    }

    func startHeartRate() {
        heartRateSession.start()
    }

    // MARK: Intern

    private func receiveEnergy(_ kilocalories: Double) {
        activeEnergy = kilocalories
        guard abs(kilocalories - sentEnergy) >= 5 else { return }
        sentEnergy = kilocalories
        connector.send(.activeEnergy(kilocalories: kilocalories))
    }

    private func beginEditing(_ current: WatchWorkoutState.CurrentSet) {
        guard editedSetID != current.setID else { return }
        editedSetID = current.setID
        editedLoad = nil
        editedReps = nil
    }

    private func apply(_ newState: WatchWorkoutState) {
        let wasActive = state.isActive
        state = newState
        if current?.setID != editedSetID {
            editedSetID = nil
            editedLoad = nil
            editedReps = nil
        }
        if newState.isActive, !wasActive {
            isStartingWorkout = false
            startTimeout?.cancel()
            heartRateSession.start()
        } else if !newState.isActive, wasActive {
            heartRateSession.stop()
            heartRate = nil
            activeEnergy = nil
            sentEnergy = 0
        }
        scheduleRestAlarm()
    }

    /// Kurzes Antippen am Handgelenk, wenn die Pause vorbei ist.
    private func scheduleRestAlarm() {
        restAlarm?.cancel()
        guard let end = state.restInterval()?.upperBound else { return }
        restAlarm = Task {
            try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow))
            guard !Task.isCancelled else { return }
            WKInterfaceDevice.current().play(.notification)
        }
    }
}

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
    /// Zählt Haken für die Bestätigungs-Animation.
    private(set) var completedCount = 0
    /// GtG-Stand vom iPhone; `nil`, bis das iPhone ihn einmal geschickt hat.
    private(set) var gtg: WatchGtGState?
    /// Eigene Tipps, die das iPhone noch nicht bestätigt hat (z. B. weil es gerade nicht erreichbar ist).
    private var gtgPendingDelta = 0

    @ObservationIgnored private let connector = WatchConnector()
    @ObservationIgnored private let heartRateSession = HeartRateSession()
    @ObservationIgnored private var restAlarm: Task<Void, Never>?

    private init() {
        connector.onState = { [weak self] state in
            self?.apply(state)
        }
        connector.onGtGState = { [weak self] gtg in
            self?.gtg = gtg
            self?.gtgPendingDelta = 0
        }
        heartRateSession.onReading = { [weak self] beatsPerMinute, date in
            self?.heartRate = beatsPerMinute
            self?.connector.send(.heartRate(beatsPerMinute: beatsPerMinute, date: date))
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

    func startHeartRate() {
        heartRateSession.start()
    }

    // MARK: Intern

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
            heartRateSession.start()
        } else if !newState.isActive, wasActive {
            heartRateSession.stop()
            heartRate = nil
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

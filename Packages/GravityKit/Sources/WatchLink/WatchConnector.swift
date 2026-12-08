import Foundation
import HealthKit
import WatchConnectivity

/// Verbindung zwischen iPhone und Apple Watch über WatchConnectivity.
///
/// Auf dem iPhone schickt sie den Trainingsstand (`send(_ state:)`) und meldet Befehle der Watch (`onCommand`).
/// Auf der Watch schickt sie Befehle (`send(_ command:)`) und meldet neue Stände (`onState`).
/// Ohne gekoppelte Watch passiert nichts: Senden ist dann ein No-op.
@MainActor
public final class WatchConnector: NSObject {
    /// iPhone: Befehl von der Watch.
    public var onCommand: (@MainActor (WatchCommand) -> Void)?
    /// Watch: neuer Stand vom iPhone.
    public var onState: (@MainActor (WatchWorkoutState) -> Void)?

    private var lastSentState: WatchWorkoutState?

    override public init() {
        super.init()
    }

    /// Startet die Verbindung. Einmal beim App-Start aufrufen.
    public func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    // MARK: iPhone → Watch

    /// Schickt den aktuellen Trainingsstand. Gleiche Stände werden nicht doppelt geschickt.
    public func send(_ state: WatchWorkoutState) {
        guard state != lastSentState else { return }
        lastSentState = state
        deliver(state)
    }

    private func deliver(_ state: WatchWorkoutState) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, canReachCounterpart(session) else { return }
        let message = WatchLinkCoding.message(for: state)
        // Der Kontext erreicht die Watch auch, wenn die App dort gerade nicht läuft; die Nachricht kommt sofort an.
        try? session.updateApplicationContext(message)
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil)
        }
    }

    #if os(iOS)
    /// Startet die Gravity-App auf der Watch, z. B. beim Trainingsstart. Ohne installierte Watch-App passiert nichts.
    public func launchWatchApp() {
        guard WCSession.isSupported(), WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        HKHealthStore().startWatchApp(with: configuration) { _, _ in }
    }
    #endif

    // MARK: Watch → iPhone

    /// Schickt einen Befehl. Ist das iPhone gerade nicht erreichbar, wird er nachgereicht (außer Puls).
    public func send(_ command: WatchCommand) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let message = WatchLinkCoding.message(for: command)
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { _ in
                // Fehlgeschlagen: als Warteschlangen-Eintrag nachreichen, damit kein Haken verloren geht.
                if case .heartRate = command { return }
                WCSession.default.transferUserInfo(WatchLinkCoding.message(for: command))
            }
        } else if case .heartRate = command {
            return
        } else {
            session.transferUserInfo(message)
        }
    }

    // MARK: Intern

    private func canReachCounterpart(_ session: WCSession) -> Bool {
        #if os(iOS)
        return session.isPaired && session.isWatchAppInstalled
        #else
        return true
        #endif
    }

    private func handle(_ payload: Payload) {
        switch payload {
        case .state(let state):
            onState?(state)
        case .command(let command):
            if command == .requestState, let lastSentState {
                deliver(lastSentState)
            }
            onCommand?(command)
        }
    }

    /// Entschlüsselter Inhalt einer Nachricht; `Sendable`, damit er sicher auf den Main Actor wechseln kann.
    private enum Payload: Sendable {
        case state(WatchWorkoutState)
        case command(WatchCommand)
    }

    nonisolated private static func decode(_ message: [String: Any]) -> Payload? {
        if let state = WatchLinkCoding.state(from: message) { return .state(state) }
        if let command = WatchLinkCoding.command(from: message) { return .command(command) }
        return nil
    }

    nonisolated private func receive(_ message: [String: Any]) {
        guard let payload = Self.decode(message) else { return }
        Task { @MainActor in
            self.handle(payload)
        }
    }
}

extension WatchConnector: WCSessionDelegate {
    nonisolated public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {
        guard activationState == .activated else { return }
        #if os(watchOS)
        // Den zuletzt geschickten Stand sofort zeigen und einen frischen anfordern.
        receive(session.receivedApplicationContext)
        Task { @MainActor in
            self.send(.requestState)
        }
        #else
        Task { @MainActor in
            if let state = self.lastSentState {
                self.deliver(state)
            }
        }
        #endif
    }

    nonisolated public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }

    nonisolated public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    nonisolated public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        receive(userInfo)
    }

    #if os(iOS)
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        // Nach einem Uhrenwechsel neu verbinden.
        WCSession.default.activate()
    }

    nonisolated public func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            if let state = self.lastSentState {
                self.deliver(state)
            }
        }
    }
    #endif
}

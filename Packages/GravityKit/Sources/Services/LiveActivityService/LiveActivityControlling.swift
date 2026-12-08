import Foundation

/// Startet, aktualisiert und beendet die Live Activity (architecture.md, Abschnitt 5: `LiveActivityService`).
///
/// Der App-Container meldet nur Zustandswechsel (Satz erledigt, Übung gewechselt, Pause).
/// Fällt die Live Activity aus, läuft das Training normal weiter.
@MainActor
public protocol LiveActivityControlling: AnyObject {
    /// `nil` beendet die Live Activity.
    func sync(_ snapshot: WorkoutActivitySnapshot?)
}

/// Attrappe für Previews und Tests.
@MainActor
public final class PreviewLiveActivityController: LiveActivityControlling {
    public private(set) var snapshot: WorkoutActivitySnapshot?

    public init() {}

    public func sync(_ snapshot: WorkoutActivitySnapshot?) {
        self.snapshot = snapshot
    }
}

/// Befehle aus den Buttons der Live Activity bzw. Dynamic Island (SY-02).
public enum WorkoutActivityCommand: Sendable {
    case completeSet
    case skipRest
    /// Pause um 15 Sekunden verlängern.
    case extendRest
    /// Wdh. des nächsten Satzes ändern, z. B. −1 oder +1.
    case adjustReps(Int)
}

/// Verbindung zwischen den Intents und dem laufenden Training. Die App setzt `handler` beim Start.
@MainActor
public enum WorkoutActivityCommands {
    public static var handler: (@MainActor (WorkoutActivityCommand) -> Void)?
}

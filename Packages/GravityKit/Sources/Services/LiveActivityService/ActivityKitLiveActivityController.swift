import ActivityKit
import Foundation

/// Echte Implementierung über ActivityKit. Aktualisiert nur lokal aus der App (ohne Push).
@MainActor
public final class ActivityKitLiveActivityController: LiveActivityControlling {
    private var lastSnapshot: WorkoutActivitySnapshot?

    public init() {}

    public func sync(_ snapshot: WorkoutActivitySnapshot?) {
        guard snapshot != lastSnapshot else { return }
        lastSnapshot = snapshot
        guard let snapshot else {
            Task { await Self.endAll() }
            return
        }
        Task { await Self.show(snapshot) }
    }

    /// Läuft ohne Actor-Bindung, weil `Activity` nicht `Sendable` ist und den Main Actor nicht verlassen dürfte.
    nonisolated private static func show(_ snapshot: WorkoutActivitySnapshot) async {
        let content = ActivityContent(state: snapshot.state, staleDate: nil)
        let activities = Activity<WorkoutActivityAttributes>.activities
        if let current = activities.first(where: { $0.attributes.startedAt == snapshot.startedAt }) {
            await current.update(content)
            return
        }
        for old in activities {
            await old.end(nil, dismissalPolicy: .immediate)
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = WorkoutActivityAttributes(workoutTitle: snapshot.title, startedAt: snapshot.startedAt)
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }

    nonisolated private static func endAll() async {
        for activity in Activity<WorkoutActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

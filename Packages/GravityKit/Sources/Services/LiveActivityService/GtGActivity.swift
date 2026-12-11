import ActivityKit
import AppIntents
import Foundation

/// Live Activity für GtG: erscheint kurz nach jedem Tipp (siehe `GtGActivityController`).
public struct GtGActivityAttributes: ActivityAttributes {
    public typealias ContentState = GtGDayState

    /// Tag der Live Activity (Tagesbeginn); am nächsten Tag beendet die App sie.
    public var day: Date

    public init(day: Date) {
        self.day = day
    }
}

/// Befehle aus Widget, Live Activity und Watch für GtG.
public enum GtGCommand: Sendable, Equatable {
    case logSet(date: Date)
    case undoLastSet(date: Date)
}

/// Verbindung zwischen den GtG-Intents und der App. Die App setzt `handler` beim Start.
@MainActor
public enum GtGCommands {
    public static var handler: (@MainActor (GtGCommand) async -> Void)?

    /// Führt den Befehl aus; ohne laufende App kommt er in die Warteschlange der App Group.
    static func run(_ command: GtGCommand) async {
        if let handler {
            await handler(command)
            return
        }
        let store = GtGSharedStore()
        switch command {
        case .logSet(let date): store.appendPending(.init(date: date, delta: 1))
        case .undoLastSet(let date): store.appendPending(.init(date: date, delta: -1))
        }
        // Das Widget lädt nach dem Intent ohnehin neu und zeigt den wartenden Tipp mit (`displayState`).
    }
}

/// „+1 Satz“ für GtG aus Homescreen-Widget und Live Activity. Als `LiveActivityIntent` läuft er im Prozess
/// der App, damit der Satz direkt in der Datenbank landet.
public struct LogGtGSetIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "GtG-Satz zählen"
    public static let description = IntentDescription("Zählt einen GtG-Satz mit den eingestellten Wiederholungen.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await GtGCommands.run(.logSet(date: .now))
        return .result()
    }
}

/// „−1“ für GtG: nimmt den letzten Satz des Tages zurück.
public struct UndoGtGSetIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "GtG-Satz zurücknehmen"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await GtGCommands.run(.undoLastSet(date: .now))
        return .result()
    }
}

/// Startet und beendet die GtG-Live-Activity.
///
/// Sie läuft nicht den ganzen Tag: Nach jedem „+1“ (oder „−1“) erscheint sie mit dem neuen Stand auf dem
/// Sperrbildschirm und verschwindet nach `visibleDuration` von selbst. Dafür wird sie gleich nach dem Start wieder
/// beendet, mit `dismissalPolicy: .after(…)`; so räumt iOS sie auch ab, wenn die App nicht mehr läuft.
/// Nur wenn `GtGSettings.showsLiveActivity` an ist (Standard aus).
@MainActor
public final class GtGActivityController {
    /// So lange bleibt die Live Activity nach einem Tipp sichtbar.
    nonisolated public static let visibleDuration: TimeInterval = 15 * 60
    /// Nach geschafftem Tagesziel kürzer.
    nonisolated public static let completedDuration: TimeInterval = 5 * 60

    public init() {}

    /// - Parameters:
    ///   - state: Tagesstand; `nil` oder ausgeschaltet beendet alles.
    ///   - showsActivity: Schalter aus den GtG-Einstellungen.
    ///   - didTap: Der Stand kommt von einem Tipp („+1“/„−1“). Nur dann erscheint die Live Activity neu.
    public func sync(_ state: GtGDayState?, showsActivity: Bool, didTap: Bool) async {
        await Self.apply(state, showsActivity: showsActivity, didTap: didTap)
    }

    nonisolated private static func apply(_ state: GtGDayState?, showsActivity: Bool, didTap: Bool) async {
        let calendar = Calendar.current
        let now = Date.now
        guard let state, state.isEnabled, showsActivity else {
            await endAll(Activity<GtGActivityAttributes>.activities)
            return
        }
        let today = calendar.startOfDay(for: now)
        let current = state.current(at: now, calendar: calendar)
        let duration = current.isComplete ? completedDuration : visibleDuration
        let content = ActivityContent(state: current, staleDate: now.addingTimeInterval(duration))

        guard didTap else {
            // Ohne Tipp nichts Neues zeigen. Läuft noch eine dauerhafte Live Activity (ältere App-Version oder
            // von gestern), wird sie jetzt befristet bzw. beendet.
            for activity in Activity<GtGActivityAttributes>.activities where activity.activityState == .active {
                if calendar.isDate(activity.attributes.day, inSameDayAs: today) {
                    await activity.end(content, dismissalPolicy: .after(now.addingTimeInterval(duration)))
                } else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
            return
        }

        // Alte Anzeige weg, neue mit dem frischen Stand zeigen.
        await endAll(Activity<GtGActivityAttributes>.activities)
        guard current.done > 0, ActivityAuthorizationInfo().areActivitiesEnabled,
              let activity = try? Activity.request(
                  attributes: GtGActivityAttributes(day: today),
                  content: content,
                  pushType: nil
              )
        else { return }
        await activity.end(content, dismissalPolicy: .after(now.addingTimeInterval(duration)))
    }

    nonisolated private static func endAll(_ activities: [Activity<GtGActivityAttributes>]) async {
        for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}

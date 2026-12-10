import ActivityKit
import AppIntents
import Foundation

/// Live Activity für GtG: läuft ab dem ersten Satz des Tages, bis das Tagesziel geschafft ist.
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

/// Startet, aktualisiert und beendet die GtG-Live-Activity.
@MainActor
public final class GtGActivityController {
    public init() {}

    /// Zeigt den Stand. Gestartet wird nur, wenn heute schon ein Satz gezählt ist und das Ziel noch offen ist;
    /// ist es geschafft, wird die Live Activity grün und verschwindet nach ein paar Minuten.
    public func sync(_ state: GtGDayState?, allowsStart: Bool) async {
        await Self.apply(state, allowsStart: allowsStart)
    }

    nonisolated private static func apply(_ state: GtGDayState?, allowsStart: Bool) async {
        let activities = Activity<GtGActivityAttributes>.activities
        let calendar = Calendar.current
        guard let state, state.isEnabled else {
            for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let today = calendar.startOfDay(for: .now)
        // Live Activities von gestern beenden.
        for activity in activities where !calendar.isDate(activity.attributes.day, inSameDayAs: today) {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        let current = state.current(at: .now, calendar: calendar)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: today) ?? .now
        let content = ActivityContent(state: current, staleDate: endOfDay)
        let running = Activity<GtGActivityAttributes>.activities.first { calendar.isDate($0.attributes.day, inSameDayAs: today) }
        if current.isComplete {
            await running?.end(content, dismissalPolicy: .after(.now.addingTimeInterval(10 * 60)))
            return
        }
        if let running {
            await running.update(content)
            return
        }
        guard allowsStart, current.done > 0, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: GtGActivityAttributes(day: today), content: content, pushType: nil)
    }
}

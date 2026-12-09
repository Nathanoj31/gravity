import AppIntents
import Foundation

/// „Satz erledigt“ aus der Live Activity (SY-02). Läuft im Prozess der App.
public struct CompleteSetIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Satz erledigt"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await WorkoutActivityCommands.handler?(.completeSet)
        return .result()
    }
}

/// „Pause überspringen“ aus der Live Activity (SY-02).
public struct SkipRestIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Pause überspringen"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await WorkoutActivityCommands.handler?(.skipRest)
        return .result()
    }
}

/// „+15 s“ Pause aus der Live Activity (SY-02).
public struct ExtendRestIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Pause verlängern"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await WorkoutActivityCommands.handler?(.extendRest)
        return .result()
    }
}

/// −1 bzw. +1 Wdh. für den nächsten Satz aus der Live Activity, ohne das iPhone zu entsperren.
public struct AdjustRepsIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Wiederholungen ändern"
    public static let isDiscoverable = false

    @Parameter(title: "Änderung")
    public var delta: Int

    public init() {
        delta = 1
    }

    public init(delta: Int) {
        self.delta = delta
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        await WorkoutActivityCommands.handler?(.adjustReps(delta))
        return .result()
    }
}

/// Macht die Intents dieses Package für App und Widget-Extension auffindbar (App Intents in Swift Packages).
public struct LiveActivityIntentsPackage: AppIntentsPackage {}

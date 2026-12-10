import Foundation

/// GtG-Stand für die Watch (Grease the Groove): Übung, Tagesziel und heute gezählte Sätze.
///
/// Wird getrennt vom Trainingsstand geschickt, damit die Watch GtG auch ohne laufendes Training zeigt.
public struct WatchGtGState: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var exerciseName: String
    public var target: Int
    public var repsPerSet: Int
    /// Tag, zu dem `done` gehört (Tagesbeginn).
    public var day: Date
    public var done: Int

    public init(isEnabled: Bool, exerciseName: String, target: Int, repsPerSet: Int, day: Date, done: Int) {
        self.isEnabled = isEnabled
        self.exerciseName = exerciseName
        self.target = max(1, target)
        self.repsPerSet = max(1, repsPerSet)
        self.day = day
        self.done = max(0, done)
    }

    /// Gezählte Sätze am Tag von `now`; nach Mitternacht 0, auch ohne neuen Stand vom iPhone.
    public func done(at now: Date, calendar: Calendar = .current) -> Int {
        calendar.isDate(day, inSameDayAs: now) ? done : 0
    }
}

enum WatchGtGCoding {
    static let key = "gtg"

    static func encode(_ state: WatchGtGState) -> Data? {
        try? JSONEncoder().encode(state)
    }

    static func state(from message: [String: Any]) -> WatchGtGState? {
        guard let data = message[key] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchGtGState.self, from: data)
    }
}

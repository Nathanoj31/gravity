/// Wiederholungs-Zielbereich, z. B. 8–12 (PL-01, Abschnitt 4.2).
public struct RepRange: Hashable, Codable, Sendable {
    public let lower: Int
    public let upper: Int

    /// Liefert `nil`, wenn der Bereich ungültig ist (untere Grenze < 1 oder größer als die obere).
    public init?(lower: Int, upper: Int) {
        guard lower >= 1, lower <= upper else { return nil }
        self.lower = lower
        self.upper = upper
    }

    public func contains(_ reps: Int) -> Bool {
        (lower...upper).contains(reps)
    }

    public var displayText: String {
        lower == upper ? "\(lower)" : "\(lower)–\(upper)"
    }
}

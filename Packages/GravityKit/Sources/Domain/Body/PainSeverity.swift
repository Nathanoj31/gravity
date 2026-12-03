/// Stärke einer Schmerz- bzw. Verletzungsnotiz (BO-06), 1 = leicht bis 5 = stark.
public struct PainSeverity: Hashable, Codable, Sendable {
    public static let range = 1...5

    public let value: Int

    /// Begrenzt den Wert auf 1–5.
    public init(_ value: Int) {
        self.value = min(max(value, Self.range.lowerBound), Self.range.upperBound)
    }
}

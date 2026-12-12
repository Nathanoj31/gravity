import SwiftUI

/// Anschauliche Vergleiche für große Zahlen in Stories, z. B. „So schwer wie 12 Elefanten“.
public enum StoryComparison {
    public struct Thing: Hashable, Sendable {
        public let emoji: String
        public let count: Double
        public let name: String
    }

    private struct Reference {
        let emoji: String
        let weight: Double
        let singular: String
        let plural: String
    }

    /// Vergleich für ein Gewicht in kg. Nimmt das größte Ding, von dem es mindestens zwei sind.
    public static func volume(_ kilograms: Double) -> Thing {
        let references = [
            Reference(emoji: "🐋", weight: 150_000, singular: "Blauwal", plural: "Blauwale"),
            Reference(emoji: "🐘", weight: 6_000, singular: "Elefant", plural: "Elefanten"),
            Reference(emoji: "🚗", weight: 1_500, singular: "Auto", plural: "Autos"),
            Reference(emoji: "🐻", weight: 400, singular: "Grizzly", plural: "Grizzlys"),
        ]
        let reference = references.first { kilograms / $0.weight >= 2 } ?? references[references.count - 1]
        let count = kilograms / reference.weight
        return Thing(emoji: reference.emoji, count: count, name: count.rounded() == 1 ? reference.singular : reference.plural)
    }
}

/// Vergleichsobjekte, die nacheinander aufploppen (höchstens 24).
public struct StoryEmojiPile: View {
    let emoji: String
    let count: Int
    let isActive: Bool

    public init(emoji: String, count: Int, isActive: Bool) {
        self.emoji = emoji
        self.count = count
        self.isActive = isActive
    }

    public var body: some View {
        let shown = min(max(count, 1), 24)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8), alignment: .leading, spacing: 4) {
            ForEach(0..<shown, id: \.self) { index in
                Text(emoji)
                    .font(.gravity(size: 30))
                    .scaleEffect(isActive ? 1 : 0.2)
                    .opacity(isActive ? 1 : 0)
                    .animation(.spring(duration: 0.5, bounce: 0.5).delay(0.7 + Double(index) * 0.04), value: isActive)
            }
        }
        .accessibilityHidden(true)
    }
}

import SwiftUI

/// Anteile als schmale, waagerechte Balken untereinander, jeweils mit kurzem Namen davor
/// (wie Bevels „Cardio-Fokus“). Für zwei bis vier Anteile in einer Kachel.
public struct MiniShareBars: View {
    public struct Share: Identifiable, Sendable {
        public var title: String
        /// Anteil zwischen 0 und 1.
        public var fraction: Double
        public var color: Color

        public var id: String { title }

        public init(title: String, fraction: Double, color: Color) {
            self.title = title
            self.fraction = fraction
            self.color = color
        }
    }

    private let shares: [Share]

    public init(_ shares: [Share]) {
        self.shares = shares
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(shares) { share in
                HStack(spacing: GravitySpacing.xxSmall) {
                    Text(share.title)
                        .font(.gravity(.caption2, weight: .medium))
                        .foregroundStyle(GravityColor.textSecondary)
                        .frame(width: 38, alignment: .leading)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    MiniProgressBar(fraction: share.fraction, color: share.color, height: 7)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

#Preview {
    MiniShareBars([
        .init(title: "Push", fraction: 0.4, color: GravityColor.Data.strength),
        .init(title: "Pull", fraction: 0.3, color: GravityColor.Data.cardio),
        .init(title: "Beine", fraction: 0.25, color: GravityColor.Data.body),
    ])
    .frame(width: 160, height: 44)
    .padding()
    .background(GravityColor.surface)
}

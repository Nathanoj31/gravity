import SwiftUI

/// Fortschritt in gleich breiten Stücken, z. B. Handstand 3 von 5: drei gefüllt, zwei leer.
///
/// Für kleine Ziele (bis etwa 10). Bei mehr Stücken wird daraus ein durchgehender Balken.
public struct SegmentBar: View {
    private let total: Int
    private let filled: Int
    private let color: Color

    public init(total: Int, filled: Int, color: Color) {
        self.total = max(total, 1)
        self.filled = min(max(filled, 0), max(total, 1))
        self.color = color
    }

    public var body: some View {
        Group {
            if total <= 10 {
                HStack(spacing: 3) {
                    ForEach(0..<total, id: \.self) { index in
                        Capsule()
                            .fill(index < filled ? color : GravityColor.surfaceElevated)
                    }
                }
            } else {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(GravityColor.surfaceElevated)
                        Capsule().fill(color)
                            .frame(width: proxy.size.width * CGFloat(filled) / CGFloat(total))
                    }
                }
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityValue("\(filled) von \(total)")
    }
}

#Preview {
    VStack(spacing: 12) {
        SegmentBar(total: 3, filled: 2, color: GravityColor.Data.strength)
        SegmentBar(total: 5, filled: 3, color: GravityColor.Data.home)
        SegmentBar(total: 1, filled: 0, color: GravityColor.Data.home)
    }
    .padding()
    .background(GravityColor.background)
}

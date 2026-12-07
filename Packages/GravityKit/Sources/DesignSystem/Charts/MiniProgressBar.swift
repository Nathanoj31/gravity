import SwiftUI

/// Schmaler, durchgehender Fortschrittsbalken, z. B. für Wochenziel oder „xx % erholt“ (BO-03).
public struct MiniProgressBar: View {
    private let fraction: Double
    private let color: Color
    private let height: CGFloat

    public init(fraction: Double, color: Color, height: CGFloat = 8) {
        self.fraction = min(max(fraction, 0), 1)
        self.color = color
        self.height = height
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(GravityColor.surfaceElevated)
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((fraction * 100).rounded())) Prozent"))
    }
}

#Preview {
    VStack(spacing: 16) {
        MiniProgressBar(fraction: 0.3, color: GravityColor.recovery(percent: 30))
        MiniProgressBar(fraction: 0.7, color: GravityColor.recovery(percent: 70))
        MiniProgressBar(fraction: 1, color: GravityColor.recovery(percent: 100))
        MiniProgressBar(fraction: 0.66, color: GravityColor.Data.strength)
    }
    .padding()
    .background(GravityColor.surface)
}

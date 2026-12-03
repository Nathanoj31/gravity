import SwiftUI

/// Segmentanzeige mit z. B. 10 Punkten, etwa für „xx % erholt“ (BO-03, Referenz 3).
public struct SegmentGauge: View {
    private let fraction: Double
    private let segments: Int
    private let color: Color

    /// - Parameter fraction: Füllgrad von 0 bis 1.
    public init(fraction: Double, segments: Int = 10, color: Color) {
        self.fraction = fraction
        self.segments = max(segments, 1)
        self.color = color
    }

    public var body: some View {
        let filled = Self.filledSegments(fraction: fraction, segments: segments)
        HStack(spacing: 3) {
            ForEach(0..<segments, id: \.self) { index in
                Capsule()
                    .fill(index < filled ? color : GravityColor.muted)
                    .frame(height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((min(max(fraction, 0), 1) * 100).rounded())) Prozent"))
    }

    /// Anzahl gefüllter Segmente, auf ganze Segmente gerundet und auf 0…`segments` begrenzt.
    public nonisolated static func filledSegments(fraction: Double, segments: Int) -> Int {
        let clamped = min(max(fraction, 0), 1)
        return Int((clamped * Double(segments)).rounded())
    }
}

/// Schmaler Fortschrittsbalken für Kacheln, z. B. Wochenziel erreicht.
public struct MiniProgressBar: View {
    private let fraction: Double
    private let color: Color

    public init(fraction: Double, color: Color) {
        self.fraction = min(max(fraction, 0), 1)
        self.color = color
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(GravityColor.muted)
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((fraction * 100).rounded())) Prozent"))
    }
}

#Preview {
    VStack(spacing: 16) {
        SegmentGauge(fraction: 0.3, color: GravityColor.recovery(percent: 30))
        SegmentGauge(fraction: 0.7, color: GravityColor.recovery(percent: 70))
        SegmentGauge(fraction: 1, color: GravityColor.recovery(percent: 100))
        MiniProgressBar(fraction: 0.66, color: GravityColor.accentDefault)
    }
    .padding()
    .background(GravityColor.surface)
}

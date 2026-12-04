import SwiftUI

/// Bereich einer `RangeScale`, z. B. „Normal“ ab 25 %.
public struct RangeBand: Identifiable, Hashable, Sendable {
    public let lowerBound: Double
    public let label: String
    public let name: String
    public let color: Color

    public var id: Double { lowerBound }

    /// - Parameters:
    ///   - lowerBound: Beginn des Bereichs; er reicht bis zum Beginn des nächsten.
    ///   - label: Beschriftung unter dem Segment, z. B. `25 %`.
    ///   - name: Einordnung in Worten, z. B. „Normal“.
    public init(from lowerBound: Double, label: String, name: String, color: Color) {
        self.lowerBound = lowerBound
        self.label = label
        self.name = name
        self.color = color
    }
}

/// Segmentierte Skala mit Markierung: Der Bereich, in dem der Wert liegt, leuchtet in seiner Farbe.
/// Darunter steht „Dein Bereich ist …“ samt Zusatzzeile.
public struct RangeScale: View {
    private let bands: [RangeBand]
    private let value: Double
    private let headline: String
    private let detail: String?

    /// - Parameter headline: Satzanfang vor der Einordnung, z. B. „Gerade ist es“.
    public init(bands: [RangeBand], value: Double, headline: String = String(localized: "Dein Bereich ist"), detail: String? = nil) {
        self.bands = bands.sorted { $0.lowerBound < $1.lowerBound }
        self.value = value
        self.headline = headline
        self.detail = detail
    }

    public var body: some View {
        let activeIndex = Self.bandIndex(for: value, lowerBounds: bands.map(\.lowerBound))
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(spacing: 4) {
                ForEach(bands.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 6) {
                        Capsule()
                            .fill(index == activeIndex ? bands[index].color : bands[index].color.opacity(0.22))
                            .frame(height: 14)
                            .overlay(alignment: .top) {
                                if index == activeIndex {
                                    Image(systemName: "arrowtriangle.down.fill")
                                        .font(.caption)
                                        .foregroundStyle(GravityColor.textPrimary)
                                        .offset(y: -10)
                                        .accessibilityHidden(true)
                                }
                            }
                        Text(bands[index].label)
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
            if let activeIndex {
                Text("\(headline) \(Text(bands[activeIndex].name).foregroundStyle(bands[activeIndex].color))")
                    .font(.title3.bold())
                    .foregroundStyle(GravityColor.textPrimary)
            }
            if let detail {
                Text(detail)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Index des Bereichs, in dem `value` liegt: der letzte, dessen Beginn nicht über dem Wert liegt.
    /// Werte unter dem ersten Bereich zählen zum ersten.
    nonisolated public static func bandIndex(for value: Double, lowerBounds: [Double]) -> Int? {
        guard !lowerBounds.isEmpty else { return nil }
        return lowerBounds.lastIndex { $0 <= value } ?? 0
    }
}

#Preview {
    RangeScale(
        bands: [
            RangeBand(from: 0, label: "0 %", name: "Wenig los", color: .green),
            RangeBand(from: 25, label: "25 %", name: "Normal", color: .mint),
            RangeBand(from: 50, label: "50 %", name: "Gut besucht", color: .orange),
            RangeBand(from: 75, label: "75 %", name: "Voll", color: .red),
        ],
        value: 41,
        headline: "Gerade ist es",
        detail: "Stand 12:18 Uhr"
    )
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

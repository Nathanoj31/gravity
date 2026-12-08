import SwiftUI

/// Scheiben einer Stangenseite als kleine Grafik (WO-05): Hülse mit Klemme, schwerste Scheibe innen.
///
/// Farben und Größen wie bei Wettkampfscheiben (25 rot, 20 blau, 15 gelb, 10 grün, 5 weiß …), damit man im Gym
/// ohne Lesen sieht, was auf die Stange kommt. Daneben steht dasselbe als Text, z. B. „20 + 10 + 2,5“.
public struct PlateStackView: View {
    private let platesPerSide: [Double]
    private let scale: CGFloat

    /// - Parameters:
    ///   - platesPerSide: Scheiben einer Seite in kg, in beliebiger Reihenfolge.
    ///   - scale: 1 für die Satzzeile, kleiner für die Pausenleiste.
    public init(platesPerSide: [Double], scale: CGFloat = 1) {
        self.platesPerSide = platesPerSide.sorted(by: >)
        self.scale = scale
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.small) {
            graphic
            VStack(alignment: .leading, spacing: 0) {
                Text("je Seite")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(GravityColor.textTertiary)
                Text(sideText)
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Scheiben je Seite: \(sideText)"))
    }

    private var graphic: some View {
        let height = PlateStyle.maxHeight * scale
        return ZStack(alignment: .leading) {
            // Hülse der Stange, ragt rechts über die Scheiben hinaus.
            Capsule()
                .fill(GravityColor.textTertiary)
                .frame(width: sleeveWidth, height: 6 * scale)
            HStack(spacing: 1.5 * scale) {
                // Klemme innen, dann die Scheiben von schwer nach leicht.
                RoundedRectangle(cornerRadius: 1.5 * scale)
                    .fill(GravityColor.textSecondary)
                    .frame(width: 4 * scale, height: 16 * scale)
                ForEach(Array(platesPerSide.enumerated()), id: \.offset) { _, weight in
                    let style = PlateStyle(weight: weight)
                    RoundedRectangle(cornerRadius: 2.5 * scale, style: .continuous)
                        .fill(style.color)
                        .overlay {
                            RoundedRectangle(cornerRadius: 2.5 * scale, style: .continuous)
                                .strokeBorder(.black.opacity(0.35), lineWidth: 0.5)
                        }
                        .frame(width: style.width * scale, height: style.height * scale)
                }
            }
            .padding(.leading, 6 * scale)
        }
        .frame(height: height, alignment: .leading)
    }

    private var sleeveWidth: CGFloat {
        let plates = platesPerSide.reduce(CGFloat(0)) { $0 + PlateStyle(weight: $1).width + 1.5 }
        return (plates + 24) * scale
    }

    private var sideText: String {
        platesPerSide.map { GravityFormat.number($0) }.joined(separator: " + ")
    }
}

/// Farbe und Größe einer Scheibe nach ihrem Gewicht in kg.
private struct PlateStyle {
    static let maxHeight: CGFloat = 40

    let color: Color
    let width: CGFloat
    let height: CGFloat

    init(weight: Double) {
        let style: (hex: UInt32, width: CGFloat, height: CGFloat) = switch weight {
        case 24.9...: (0xD9433B, 9, Self.maxHeight)
        case 19.9...: (0x3D6FD8, 8, Self.maxHeight)
        case 14.9...: (0xE8C22F, 7, 36)
        case 9.9...: (0x3FA35B, 6, 31)
        case 4.9...: (0xEDEDED, 5, 25)
        case 2.4...: (0xC0392B, 4, 20)
        case 1.2...: (0xB8BCC4, 4, 17)
        default: (0x8A8E96, 3, 14)
        }
        color = Color(hex: style.hex)
        width = style.width
        height = style.height
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 20) {
        PlateStackView(platesPerSide: [20, 10, 2.5])
        PlateStackView(platesPerSide: [25, 25, 15, 5, 1.25])
        PlateStackView(platesPerSide: [10, 5], scale: 0.7)
    }
    .padding()
    .background(GravityColor.surface)
    .gravityTheme()
}

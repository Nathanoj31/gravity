import SwiftUI

/// Was auf die Stange kommt (WO-05), als Seitenansicht der ganzen Langhantel: in der Mitte die Griffstange,
/// links und rechts gespiegelt Bund, Scheiben (schwerste innen) mit dem Gewicht auf dem Rand und Verschluss.
/// Darunter dasselbe als Text („pro Seite 20 + 15 + 5“).
///
/// Farben und Höhen wie bei Wettkampfscheiben (25 rot, 20 blau, 15 gelb, 10 grün, 5 weiß …), damit man im Gym
/// ohne Lesen sieht, was auf die Stange kommt. Ein Verlauf über jede Scheibe lässt sie rund wirken.
/// Passt die Stange nicht in die Breite, wird sie kleiner statt abgeschnitten.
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
        VStack(alignment: .leading, spacing: 6 * scale) {
            ViewThatFits(in: .horizontal) {
                ForEach([CGFloat(1), 0.8, 0.62], id: \.self) { factor in
                    BarbellGraphic(platesPerSide: platesPerSide, scale: scale * factor)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("pro Seite")
                    .foregroundStyle(GravityColor.textTertiary)
                Text(sideText)
                    .foregroundStyle(GravityColor.textSecondary)
                    .fontWeight(.bold)
                    .monospacedDigit()
            }
            .font(.gravity(.footnote, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Pro Seite auflegen: \(sideText) Kilogramm"))
    }

    private var sideText: String {
        platesPerSide.map { GravityFormat.number($0) }.joined(separator: " + ")
    }
}

/// Die ganze Langhantel: linke Seite gespiegelt, Griffstange, rechte Seite.
private struct BarbellGraphic: View {
    let platesPerSide: [Double]
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            BarbellSleeve(platesPerSide: platesPerSide, scale: scale, isMirrored: true)
            Rectangle()
                .fill(BarbellSleeve.metal)
                .frame(height: 7 * scale)
                .frame(minWidth: 24 * scale, idealWidth: 24 * scale, maxWidth: 90 * scale)
            BarbellSleeve(platesPerSide: platesPerSide, scale: scale, isMirrored: false)
        }
        .frame(height: BarbellSleeve.height * scale)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
    }
}

/// Eine Hülse von innen nach außen: Bund, Scheiben von schwer nach leicht, Verschluss, Hülsenende.
/// Die linke Seite ist gespiegelt, die Zahlen darauf bleiben lesbar.
private struct BarbellSleeve: View {
    static let height: CGFloat = 64
    private static let plateSpacing: CGFloat = 1.5

    let platesPerSide: [Double]
    let scale: CGFloat
    let isMirrored: Bool

    var body: some View {
        HStack(spacing: Self.plateSpacing * scale) {
            // Bund innen.
            RoundedRectangle(cornerRadius: 2 * scale)
                .fill(Self.metal)
                .frame(width: 6 * scale, height: 22 * scale)
            ForEach(Array(platesPerSide.enumerated()), id: \.offset) { _, weight in
                PlateSide(weight: weight, scale: scale, isMirrored: isMirrored)
            }
            // Verschluss außen.
            RoundedRectangle(cornerRadius: 2 * scale)
                .fill(Color(hex: 0x2B2D33))
                .overlay {
                    RoundedRectangle(cornerRadius: 2 * scale).strokeBorder(Color(hex: 0x55585F), lineWidth: 1)
                }
                .frame(width: 7 * scale, height: 18 * scale)
                .padding(.leading, 1 * scale)
            // Hülsenende ragt über den Verschluss hinaus.
            Color.clear.frame(width: 12 * scale, height: 1)
        }
        .background {
            RoundedRectangle(cornerRadius: 4 * scale, style: .continuous)
                .fill(Self.metal)
                .frame(height: 12 * scale)
        }
        .scaleEffect(x: isMirrored ? -1 : 1)
    }

    /// Gebürstetes Metall: oben hell, unten dunkel.
    static let metal = LinearGradient(
        colors: [Color(hex: 0xD9DBE0), Color(hex: 0x8D9097), Color(hex: 0x5C5F66)],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Eine Scheibe von der Seite: farbiger Rand mit Verlauf (Kante dunkel, Glanzlicht links), Gewicht hochkant.
private struct PlateSide: View {
    /// Licht von links: dunkle Kante, Glanz, Grundfarbe, wieder dunkle Kante.
    private static let shading = LinearGradient(
        stops: [
            .init(color: .black.opacity(0.45), location: 0),
            .init(color: .white.opacity(0.18), location: 0.18),
            .init(color: .white.opacity(0), location: 0.45),
            .init(color: .black.opacity(0.15), location: 0.85),
            .init(color: .black.opacity(0.5), location: 1),
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    let weight: Double
    let scale: CGFloat
    /// Auf der gespiegelten Seite wird die Zahl zurückgespiegelt, damit sie lesbar bleibt.
    var isMirrored = false

    var body: some View {
        let style = PlateStyle(weight: weight)
        let width = style.thickness * scale
        let height = style.height * scale
        let shape = RoundedRectangle(cornerRadius: min(4, style.thickness / 3) * scale, style: .continuous)
        shape
            .fill(style.color)
            .overlay { shape.fill(Self.shading) }
            .overlay {
                RoundedRectangle(cornerRadius: 2 * scale)
                    .strokeBorder(.black.opacity(0.18), lineWidth: 1)
                    .padding(.horizontal, 1 * scale)
                    .padding(.vertical, 3 * scale)
            }
            .overlay {
                Text(GravityFormat.number(weight))
                    .font(.gravity(size: min(10, style.thickness * 0.62) * scale, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(style.isLight ? Color.black.opacity(0.85) : .white)
                    .lineLimit(1)
                    .fixedSize()
                    .rotationEffect(.degrees(-90))
                    .scaleEffect(x: isMirrored ? -1 : 1)
            }
            .frame(width: width, height: height)
    }
}

/// Farbe, Dicke und Höhe einer Scheibe nach ihrem Gewicht in kg.
private struct PlateStyle {
    let color: Color
    let thickness: CGFloat
    let height: CGFloat
    /// Helle Scheiben (gelb, weiß, silber) bekommen dunkle Schrift.
    let isLight: Bool

    init(weight: Double) {
        switch weight {
        case 24.9...: self.init(hex: 0xD9433B, thickness: 20, height: 64, isLight: false)
        case 19.9...: self.init(hex: 0x3D6FD8, thickness: 18, height: 64, isLight: false)
        case 14.9...: self.init(hex: 0xE8C22F, thickness: 16, height: 56, isLight: true)
        case 9.9...: self.init(hex: 0x3FA35B, thickness: 14, height: 48, isLight: false)
        case 4.9...: self.init(hex: 0xEDEDED, thickness: 12, height: 38, isLight: true)
        case 2.4...: self.init(hex: 0xC0392B, thickness: 10, height: 30, isLight: false)
        case 1.2...: self.init(hex: 0xB8BCC4, thickness: 9, height: 26, isLight: true)
        default: self.init(hex: 0x8A8E96, thickness: 8, height: 22, isLight: false)
        }
    }

    private init(hex: UInt32, thickness: CGFloat, height: CGFloat, isLight: Bool) {
        color = Color(hex: hex)
        self.thickness = thickness
        self.height = height
        self.isLight = isLight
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

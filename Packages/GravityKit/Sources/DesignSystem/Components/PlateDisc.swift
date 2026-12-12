import SwiftUI

/// Runde Hantelscheibe von vorne mit Gewicht in der Mitte, z. B. „20“ auf Blau.
///
/// Farben wie bei Wettkampfscheiben (25 rot, 20 blau, 15 gelb, 10 grün, 5 weiß, kleine grau).
/// Nicht vorhandene Scheiben erscheinen blass. Genutzt in den Plattenrechner-Einstellungen.
public struct PlateDisc: View {
    private let weight: Double
    private let isAvailable: Bool
    private let size: CGFloat

    public init(weight: Double, isAvailable: Bool = true, size: CGFloat = 52) {
        self.weight = weight
        self.isAvailable = isAvailable
        self.size = size
    }

    public var body: some View {
        let color = Self.color(for: weight)
        Circle()
            .fill(color.gradient)
            .overlay {
                Circle().strokeBorder(.black.opacity(0.3), lineWidth: size * 0.07)
            }
            .overlay {
                Text(GravityFormat.number(weight))
                    .font(.gravity(size: size * 0.3, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(size * 0.12)
                    .foregroundStyle(Self.isLight(weight) ? Color.black : Color.white)
            }
            .frame(width: size, height: size)
            .opacity(isAvailable ? 1 : 0.25)
    }

    /// Farbe einer Scheibe nach ihrem Gewicht in kg.
    public static func color(for weight: Double) -> Color {
        switch weight {
        case 24.9...: Color(hex: 0xD9433B)
        case 19.9...: Color(hex: 0x3D6FD8)
        case 14.9...: Color(hex: 0xE8C22F)
        case 9.9...: Color(hex: 0x3FA35B)
        case 4.9...: Color(hex: 0xEDEDED)
        case 2.4...: Color(hex: 0xC0392B)
        case 1.2...: Color(hex: 0xB8BCC4)
        default: Color(hex: 0x8A8E96)
        }
    }

    /// Helle Scheiben (15, 5, 1,25) bekommen dunkle Schrift.
    private static func isLight(_ weight: Double) -> Bool {
        (14.9..<19.9).contains(weight) || (4.9..<9.9).contains(weight) || (1.2..<2.4).contains(weight)
    }
}

#Preview {
    HStack {
        ForEach([25, 20, 15, 10, 5, 2.5, 1.25], id: \.self) { PlateDisc(weight: $0, size: 44) }
        PlateDisc(weight: 0.5, isAvailable: false, size: 44)
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}

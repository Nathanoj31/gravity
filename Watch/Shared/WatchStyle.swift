import SwiftUI

// Aussehen der Watch-App und ihrer Komplikationen wie in der iPhone-App (eigenes Design, 13.12.2026):
// OLED-Schwarz, Sora, Eckmarken, Neon-Datenfarben, roter Akzent nur für die Hauptaktion.
// Die Watch bindet das DesignSystem nicht ein, damit sie klein bleibt; Werte hier von Hand gleich halten.

/// Farben wie `GravityColor` im DesignSystem.
enum WatchColor {
    /// `GravityColor.accentDefault`: Start-Knopf, Hauptaktion.
    static let accent = Color(red: 1, green: 48 / 255, blue: 48 / 255)
    /// `GravityColor.Status.success`
    static let success = Color(red: 0, green: 224 / 255, blue: 138 / 255)
    static let heart = Color(red: 1, green: 77 / 255, blue: 109 / 255)
    /// Fläche von Zweitknöpfen und leeren Balken.
    static let tile = Color.white.opacity(0.14)
    static let secondary = Color.white.opacity(0.62)
    static let tertiary = Color.white.opacity(0.42)
    /// `GravityColor.cornerMark`
    static let cornerMark = Color.white.opacity(0.45)
    /// `GravityColor.Data.strength`: Kraft, GtG.
    static let strength = Color(red: 1, green: 106 / 255, blue: 43 / 255)
    /// `GravityColor.Status.warning`: Serie.
    static let streak = Color(red: 1, green: 184 / 255, blue: 0)
    /// `GravityColor.Data.home`: Zuhause-Einheiten.
    static let home = Color(red: 199 / 255, green: 125 / 255, blue: 1)
    /// `GravityColor.Data.occupancy`
    static let occupancy = Color(red: 177 / 255, green: 92 / 255, blue: 1)
    /// `GravityColor.Data.records`
    static let record = Color(red: 1, green: 95 / 255, blue: 162 / 255)

    /// Farbe eines Wochenziel-Bausteins: Gym rot, GtG orange, Zuhause violett.
    static func part(key: String) -> Color {
        switch key {
        case "gym": accent
        case "gtg": strength
        default: home
        }
    }
}

// MARK: - Schrift

extension Font {
    /// Sora wie in der App (`Font.gravity`). Dateien in Watch/Shared/Fonts, eingetragen unter `UIAppFonts`.
    /// Fehlt die Schrift, nimmt SwiftUI von selbst die Systemschrift.
    static func watch(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        let face = weight ?? (style == .headline ? .semibold : .regular)
        return .custom(WatchTypeface.name(face), size: WatchTypeface.size(style), relativeTo: style)
    }

    /// Feste Größe in Sora, z. B. für große Zahlen.
    static func watch(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(WatchTypeface.name(weight), fixedSize: size * WatchTypeface.scale)
    }
}

private enum WatchTypeface {
    /// Sora läuft breiter als SF Pro, wie in der App leicht kleiner.
    static let scale: CGFloat = 0.9

    static func name(_ weight: Font.Weight) -> String {
        switch weight {
        case .medium: "Sora-Medium"
        case .semibold: "Sora-SemiBold"
        case .bold, .heavy, .black: "Sora-Bold"
        default: "Sora-Regular"
        }
    }

    static func size(_ style: Font.TextStyle) -> CGFloat {
        let base: CGFloat = switch style {
        case .largeTitle: 32
        case .title: 26
        case .title2: 22
        case .title3: 19
        case .headline, .body: 16
        case .callout: 15
        case .subheadline: 14
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 16
        }
        return base * scale
    }
}

// MARK: - Flächen

/// Eckmarken oben links und unten rechts, wie `CornerMarks` im DesignSystem.
struct WatchCornerMarks: Shape {
    var length: CGFloat = 11
    var radius: CGFloat = 5

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        return path
    }
}

extension View {
    /// Eckmarken als einzige „Fläche“ um einen Block.
    func watchCornerMarks() -> some View {
        padding(.horizontal, 9)
            .padding(.vertical, 8)
            .overlay {
                WatchCornerMarks()
                    .stroke(WatchColor.cornerMark, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .allowsHitTesting(false)
            }
    }

    /// Kleine Abschnittsüberschrift in Versalien, z. B. „HEUTE“.
    func watchCaption(_ color: Color = WatchColor.tertiary) -> some View {
        font(.watch(size: 10.5, weight: .bold))
            .textCase(.uppercase)
            .tracking(1.1)
            .foregroundStyle(color)
    }

    /// Leuchten für Neon-Elemente.
    func watchGlow(_ color: Color, radius: CGFloat = 6) -> some View {
        shadow(color: color.opacity(0.7), radius: radius)
    }
}

/// Segmentbalken, z. B. Gym 2 von 3.
struct WatchSegmentBar: View {
    let filled: Int
    let total: Int
    let color: Color
    var height: CGFloat = 6

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<max(total, 1), id: \.self) { index in
                Capsule()
                    .fill(index < filled ? color : WatchColor.tile)
                    .shadow(color: index < filled ? color.opacity(0.6) : .clear, radius: 4)
                    .frame(height: height)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("\(min(filled, total)) von \(total)"))
    }
}

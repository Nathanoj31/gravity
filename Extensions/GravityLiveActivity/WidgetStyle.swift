import SwiftUI
import WidgetKit

// Aussehen der Widgets und Live Activities wie in der App (Runde 5, Wahl 8B vom 13.12.2026):
// Schwarz, Sora, Sternenhimmel, Eckmarken, roter Akzent. Die Extension bindet das DesignSystem bewusst
// nicht ein, damit sie klein bleibt; Werte hier daher von Hand gleich halten.

/// Farben wie `GravityColor` im DesignSystem.
enum WidgetColor {
    static let background = Color.black
    /// Spur von Punkten und Ringen.
    static let surface = Color.white.opacity(0.16)
    static let secondary = Color.white.opacity(0.62)
    static let tertiary = Color.white.opacity(0.45)
    /// `GravityColor.outline`: Kontur von Zweitknöpfen.
    static let outline = Color.white.opacity(0.3)
    /// `GravityColor.cornerMark`
    static let cornerMark = Color.white.opacity(0.45)
    /// `GravityColor.Data.strength`
    static let strength = Color(red: 1, green: 106 / 255, blue: 43 / 255)
    /// `GravityColor.Status.warning` (Serie)
    static let streak = Color(red: 1, green: 184 / 255, blue: 0)
    /// `GravityColor.Status.success`
    static let success = Color(red: 0, green: 224 / 255, blue: 138 / 255)
    /// `GravityColor.Data.home` (Zuhause-Einheiten)
    static let home = Color(red: 199 / 255, green: 125 / 255, blue: 1)
    /// `GravityColor.Data.occupancy`
    static let occupancy = Color(red: 177 / 255, green: 92 / 255, blue: 1)
    /// `GravityColor.accentDefault` (Start-Taste, Hauptknopf)
    static let accent = Color(red: 1, green: 48 / 255, blue: 48 / 255)
}

/// Farben der Live Activities.
enum ActivityColor {
    static let accent = WidgetColor.accent
    static let heart = Color(red: 1, green: 77 / 255, blue: 109 / 255)
    /// Aktive kcal, wie `GravityColor.Data.strength`.
    static let energy = Color(red: 1, green: 106 / 255, blue: 43 / 255)
    static let secondary = Color.white.opacity(0.62)
    static let tertiary = Color.white.opacity(0.38)
    static let muted = Color.white.opacity(0.18)
    static let background = Color.black
}

// MARK: - Schrift

extension Font {
    /// Sora wie in der App (`Font.gravity`), Dateien liegen in Fonts/ und stehen unter `UIAppFonts`.
    /// Fehlt die Schrift, nimmt SwiftUI von selbst die Systemschrift.
    static func widget(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        let face = weight ?? (style == .headline ? .semibold : .regular)
        return .custom(WidgetTypeface.name(face), size: WidgetTypeface.size(style), relativeTo: style)
    }

    /// Feste Größe in Sora.
    static func widget(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(WidgetTypeface.name(weight), fixedSize: size * WidgetTypeface.scale)
    }
}

private enum WidgetTypeface {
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
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
        return base * scale
    }
}

// MARK: - Fläche

/// Hintergrund jedes Widgets: Schwarz, feiner Sternenhimmel und zwei Eckmarken wie die Kacheln der App.
struct WidgetBackdrop: View {
    /// Abstand der Eckmarken vom Rand.
    var inset: CGFloat = 10

    var body: some View {
        ZStack {
            Color.black
            WidgetStars()
            WidgetCornerMarks()
                .stroke(WidgetColor.cornerMark, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .padding(inset)
        }
    }
}

/// Feste Sterne (ohne Zufall, damit sich das Widget beim Neuladen nicht verändert).
struct WidgetStars: View {
    /// Position (0…1), Größe und Helligkeit je Stern.
    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, opacity: Double)] = (0..<26).map { index in
        let value = Double(index)
        let x = (value * 0.618_034).truncatingRemainder(dividingBy: 1)
        let y = (value * 0.414_214 + 0.13).truncatingRemainder(dividingBy: 1)
        let size: CGFloat = index.isMultiple(of: 7) ? 1.8 : (index.isMultiple(of: 3) ? 1.3 : 1)
        let opacity = index.isMultiple(of: 5) ? 0.55 : 0.28
        return (CGFloat(x), CGFloat(y), size, opacity)
    }

    var body: some View {
        GeometryReader { proxy in
            ForEach(Self.stars.indices, id: \.self) { index in
                let star = Self.stars[index]
                Circle()
                    .fill(.white.opacity(star.opacity))
                    .frame(width: star.size, height: star.size)
                    .position(x: star.x * proxy.size.width, y: star.y * proxy.size.height)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Eckmarken oben links und unten rechts, wie `CornerMarks` im DesignSystem.
struct WidgetCornerMarks: Shape {
    var length: CGFloat = 20
    var radius: CGFloat = 6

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
    /// Widget-Hintergrund wie in der App.
    func gravityWidgetBackground() -> some View {
        containerBackground(for: .widget) { WidgetBackdrop() }
    }

    /// Zweitknopf mit Kontur statt grauer Fläche; `isProminent` füllt rot.
    func widgetButtonBackground<S: InsettableShape>(isProminent: Bool, in shape: S) -> some View {
        background {
            if isProminent {
                shape.fill(WidgetColor.accent)
            } else {
                shape.strokeBorder(WidgetColor.outline, lineWidth: 1.5)
            }
        }
    }
}

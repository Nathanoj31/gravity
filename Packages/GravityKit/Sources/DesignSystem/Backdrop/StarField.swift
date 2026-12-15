import SwiftUI

/// Sternenhimmel als Seitenhintergrund (Weltraum-Look, zuerst im Skill-Baum).
///
/// Der Himmel ist „unendlich lang“ und scrollt mit dem Inhalt mit: Ein Stern bleibt immer hinter
/// demselben Text (Jonathans Wunsch, 15.12.2026). Dafür wird ein nahtlos kachelbares Stück Himmel
/// einmal als Bild gezeichnet (`StarTileCache`) und nur noch gekachelt und verschoben. Beim Scrollen
/// wird also nichts neu gezeichnet, nur eine Ebene bewegt.
public struct StarField: View {
    private let scrollOffset: CGFloat
    private let style: StarFieldStyle
    @Environment(\.displayScale) private var displayScale

    /// - Parameters:
    ///   - scrollOffset: Wie weit der Inhalt nach oben gescrollt ist (0 = ganz oben). Die Sterne wandern 1:1 mit.
    ///   - style: Helligkeit und Weichheit der Sterne.
    public init(scrollOffset: CGFloat = 0, style: StarFieldStyle = .standard) {
        self.scrollOffset = scrollOffset
        self.style = style
    }

    public var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > 0 {
                let tileHeight = StarFieldStyle.tileHeight
                StarTileCache.image(width: proxy.size.width, style: style, scale: displayScale)
                    .resizable(resizingMode: .tile)
                    .frame(width: proxy.size.width, height: proxy.size.height + tileHeight)
                    .offset(y: -Self.shift(for: scrollOffset, tileHeight: tileHeight))
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Verschiebung innerhalb einer Kachel, immer in `0..<tileHeight`. Auch beim Überziehen oben
    /// (negativer Offset) läuft der Himmel nahtlos weiter.
    static func shift(for offset: CGFloat, tileHeight: CGFloat) -> CGFloat {
        let remainder = offset.truncatingRemainder(dividingBy: tileHeight)
        return remainder < 0 ? remainder + tileHeight : remainder
    }
}

/// Aussehen der Sterne. Jonathan wählte am 15.12.2026 Variante B: etwas dunkler und ein Hauch Unschärfe,
/// damit der Text ruhiger davor steht (Vorschau: project-files/sternenhimmel-scroll/varianten.png).
public struct StarFieldStyle: Hashable, Sendable {
    /// Faktor auf die Helligkeit jedes Sterns (1 = wie bis Dezember 2026).
    public var brightness: Double
    /// Unschärfe der Sterne in Punkten (0 = scharf).
    public var blurRadius: Double

    public init(brightness: Double, blurRadius: Double = 0) {
        self.brightness = brightness
        self.blurRadius = blurRadius
    }

    /// Höhe eines nahtlosen Himmelsstücks; danach wiederholt sich das Muster.
    public static let tileHeight: CGFloat = 900

    /// Der in der App verwendete Look (Variante B).
    public static let standard = Self(brightness: 0.6, blurRadius: 0.6)
}

// MARK: - Kachel

/// Ein gezeichnetes Himmelsstück je Breite, Stil und Bildschirm-Auflösung. Wird nur einmal erzeugt und
/// von allen Seiten geteilt (wenig Speicher, kein Neuzeichnen beim Scrollen).
@MainActor
enum StarTileCache {
    private struct Key: Hashable {
        let width: Int
        let style: StarFieldStyle
        let scale: Double
    }

    private static var images: [Key: Image] = [:]

    static func image(width: CGFloat, style: StarFieldStyle, scale: CGFloat) -> Image {
        let key = Key(width: Int(width.rounded(.up)), style: style, scale: Double(scale))
        if let cached = images[key] { return cached }
        let size = CGSize(width: CGFloat(key.width), height: StarFieldStyle.tileHeight)
        let renderer = ImageRenderer(content: StarTileCanvas(size: size, style: style))
        renderer.scale = scale
        let image = renderer.cgImage.map { Image(decorative: $0, scale: scale) } ?? Image(decorative: "")
        images[key] = image
        return image
    }
}

/// Zeichnet ein Himmelsstück, das oben und unten nahtlos aneinanderpasst: Sterne am Rand werden
/// zusätzlich auf der Gegenseite gezeichnet, damit auch ihr Schein nicht abgeschnitten wird.
private struct StarTileCanvas: View {
    let size: CGSize
    let style: StarFieldStyle

    /// Dichte wie beim bisherigen Himmel: 140 Sterne auf einem iPhone-Bildschirm (393 × 852 pt).
    private static let starsPerPoint = 140.0 / (393.0 * 852.0)
    private static let seed: UInt64 = 42

    private struct Star {
        let center: CGPoint
        let radius: Double
        let opacity: Double
    }

    var body: some View {
        Canvas { context, canvasSize in
            draw(makeStars(in: canvasSize), in: &context, height: canvasSize.height)
        }
        .frame(width: size.width, height: size.height)
    }

    private func makeStars(in size: CGSize) -> [Star] {
        var generator = SeededGenerator(seed: Self.seed)
        let count = Int((Double(size.width * size.height) * Self.starsPerPoint).rounded())
        return (0..<count).map { _ in
            let x = Double.random(in: 0...1, using: &generator) * size.width
            let y = Double.random(in: 0...1, using: &generator) * size.height
            let radius = Double.random(in: 0.4...1.4, using: &generator)
            let opacity = Double.random(in: 0.15...0.6, using: &generator) * style.brightness
            return Star(center: CGPoint(x: x, y: y), radius: radius, opacity: opacity)
        }
    }

    private func draw(_ stars: [Star], in context: inout GraphicsContext, height: CGFloat) {
        let blur = style.blurRadius
        context.drawLayer { layer in
            if blur > 0 { layer.addFilter(.blur(radius: blur)) }
            let margin = blur * 3 + 2
            for star in stars {
                var copies = [star.center.y]
                if star.center.y < margin { copies.append(star.center.y + height) }
                if star.center.y > height - margin { copies.append(star.center.y - height) }
                for y in copies {
                    let rect = CGRect(
                        x: star.center.x - star.radius,
                        y: y - star.radius,
                        width: star.radius * 2,
                        height: star.radius * 2
                    )
                    layer.fill(Path(ellipseIn: rect), with: .color(.white.opacity(star.opacity)))
                }
            }
        }
    }
}

/// Einfacher, reproduzierbarer Zufallsgenerator (SplitMix64).
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

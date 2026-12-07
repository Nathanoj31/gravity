import SwiftUI

/// Bildmarke von Gravity: Planet mit Ring als rote Linienzeichnung, wie im App-Icon.
/// Gezeichnet statt als Bild, damit sie in jeder Größe scharf bleibt.
/// Maße folgen der Vorlage in `tools/app-icon/icons.js` (`orbitLine`, Raster 1024).
public struct GravityLogo: View {
    private let color: Color

    public init(color: Color = GravityColor.accentDefault) {
        self.color = color
    }

    public var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / Geometry.canvas
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            drawBackRing(in: context)
            drawPlanet(in: context)
            drawFrontRing(in: context)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// Hintere Ringhälfte, hinter dem Planeten ausgespart.
    private func drawBackRing(in context: GraphicsContext) {
        context.drawLayer { layer in
            layer.rotate(by: Geometry.tilt)
            layer.clip(to: Geometry.backHalf)
            layer.stroke(Geometry.ring, with: .color(color), lineWidth: Geometry.line)
            layer.rotate(by: -Geometry.tilt)
            layer.blendMode = .clear
            layer.fill(Geometry.planetCutout, with: .color(.black))
        }
    }

    /// Planet als Kontur, mit Fuge dort, wo die vordere Ringhälfte drüberläuft.
    private func drawPlanet(in context: GraphicsContext) {
        context.drawLayer { layer in
            layer.stroke(Geometry.planet, with: .color(color), lineWidth: Geometry.line)
            layer.rotate(by: Geometry.tilt)
            layer.clip(to: Geometry.frontHalf)
            layer.blendMode = .clear
            layer.stroke(Geometry.ring, with: .color(.black), lineWidth: Geometry.gap)
        }
    }

    private func drawFrontRing(in context: GraphicsContext) {
        context.drawLayer { layer in
            layer.rotate(by: Geometry.tilt)
            layer.clip(to: Geometry.frontHalf)
            layer.stroke(Geometry.ring, with: .color(color), lineWidth: Geometry.line)
        }
    }

    /// Maße im 1024er-Raster des App-Icons, Ursprung in der Mitte.
    private enum Geometry {
        static let canvas: CGFloat = 1024
        static let line: CGFloat = 30
        static let gap: CGFloat = 74
        static let tilt = Angle.degrees(-22)
        static let planetRadius: CGFloat = 200
        static let ring = Path(ellipseIn: CGRect(x: -400, y: -104, width: 800, height: 208))
        static let planet = circle(radius: planetRadius)
        static let planetCutout = circle(radius: planetRadius + line / 2)
        static let backHalf = Path(CGRect(x: -600, y: -600, width: 1200, height: 600))
        static let frontHalf = Path(CGRect(x: -600, y: 0, width: 1200, height: 600))

        static func circle(radius: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        }
    }
}

/// Das App-Icon im Kleinen: Bildmarke auf dunkler, abgerundeter Fläche,
/// z. B. oben in den Einstellungen.
public struct GravityAppIcon: View {
    private let size: CGFloat

    public init(size: CGFloat = 44) {
        self.size = size
    }

    public var body: some View {
        GravityLogo()
            .frame(width: size, height: size)
            .background(
                RadialGradient(
                    colors: [Color(hex: 0x1C1C20), Color(hex: 0x050506)],
                    center: UnitPoint(x: 0.5, y: 0.38),
                    startRadius: 0,
                    endRadius: size * 0.75
                ),
                in: .rect(cornerRadius: size * 0.2237, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
                    .strokeBorder(GravityColor.panelBorder, lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 20) {
        GravityAppIcon(size: 120)
        GravityAppIcon()
        GravityLogo().frame(width: 60)
    }
    .padding()
    .background(GravityColor.background)
}

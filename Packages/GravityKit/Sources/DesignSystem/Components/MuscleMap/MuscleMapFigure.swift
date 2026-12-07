import Domain
import SwiftUI

/// Flache Mini-Figur für Übungs-Vorschaubilder: Körperteile als einfache Formen.
/// Koordinaten liegen in einem Raster von 24 × 48 Punkten (Kopf oben, Füße unten).
/// Form ändern = Werte hier anpassen; die Vorschau unten zeigt alle Ansichten.
enum MuscleMapFigure {
    /// Ansicht der Figur: Muskeln der Vorderseite oder der Rückseite.
    enum Side {
        case front
        case back
    }

    /// Ein Körperteil der Figur; ohne Muskeln bei Kopf und Hüfte.
    struct Part {
        let muscles: Set<MuscleGroup>
        let path: Path
    }

    /// Alle Teile einer Ansicht in Zeichenreihenfolge.
    static func parts(_ side: Side) -> [Part] {
        switch side {
        case .front: frontParts
        case .back: backParts
        }
    }

    /// Ausschnitt (Ursprung oben links, Kantenlänge `cropSize`) für eine Körperregion.
    static func cropOrigin(for region: BodyRegion?) -> CGPoint {
        switch region {
        case .lowerBody: CGPoint(x: -1, y: 22)
        case .core: CGPoint(x: -1, y: 6)
        case .upperBody, nil: CGPoint(x: -1, y: -1)
        }
    }

    static let cropSize: CGFloat = 26

    // MARK: - Vorderseite

    private static let frontParts: [Part] = [
        Part(muscles: [], path: head),
        Part(muscles: [.frontDelts, .sideDelts], path: delts),
        Part(muscles: [.chest], path: mirrored(chestLeft)),
        Part(muscles: [.biceps], path: upperArms),
        Part(muscles: [.forearms], path: forearms),
        Part(muscles: [.abs], path: Path(roundedRect: CGRect(x: 8.4, y: 15.5, width: 7.2, height: 8.6), cornerRadius: 1.6)),
        Part(muscles: [], path: hips),
        Part(muscles: [.quads, .adductors], path: mirrored(quadLeft)),
        Part(muscles: [.calves], path: calves),
    ]

    // MARK: - Rückseite

    private static let backParts: [Part] = [
        Part(muscles: [], path: head),
        Part(muscles: [.rearDelts], path: delts),
        Part(muscles: [.upperBack], path: upperBack),
        Part(muscles: [.lats], path: mirrored(latLeft)),
        Part(muscles: [.lowerBack], path: Path(roundedRect: CGRect(x: 9, y: 20.6, width: 6, height: 3.6), cornerRadius: 1.2)),
        Part(muscles: [.triceps], path: upperArms),
        Part(muscles: [.forearms], path: forearms),
        Part(muscles: [.glutes, .abductors], path: mirrored(gluteLeft)),
        Part(muscles: [.hamstrings], path: mirrored(hamstringLeft)),
        Part(muscles: [.calves], path: calves),
    ]

    // MARK: - Gemeinsame Formen

    private static let head = Path(ellipseIn: CGRect(x: 8.9, y: 0.9, width: 6.2, height: 6.2))

    private static let delts: Path = {
        var path = Path()
        path.addEllipse(in: CGRect(x: 3.1, y: 8.3, width: 5, height: 4.6))
        path.addEllipse(in: CGRect(x: 15.9, y: 8.3, width: 5, height: 4.6))
        return path
    }()

    private static let upperArms = pair(CGRect(x: 3, y: 13.2, width: 3.1, height: 7.6), radius: 1.5)
    private static let forearms = pair(CGRect(x: 2.4, y: 21.4, width: 2.8, height: 7), radius: 1.4)
    private static let calves = pair(CGRect(x: 7.9, y: 39, width: 3.3, height: 8), radius: 1.5)

    private static let hips: Path = {
        var path = Path()
        path.addLines([CGPoint(x: 8, y: 24.6), CGPoint(x: 16, y: 24.6), CGPoint(x: 16.4, y: 27.2), CGPoint(x: 7.6, y: 27.2)])
        path.closeSubpath()
        return path
    }()

    private static let upperBack: Path = {
        var path = Path()
        path.addLines([CGPoint(x: 8.2, y: 8.4), CGPoint(x: 15.8, y: 8.4), CGPoint(x: 15.2, y: 13.8), CGPoint(x: 8.8, y: 13.8)])
        path.closeSubpath()
        return path
    }()

    private static let chestLeft: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 8, y: 9.2))
        path.addLine(to: CGPoint(x: 11.6, y: 9.2))
        path.addLine(to: CGPoint(x: 11.6, y: 14.8))
        path.addQuadCurve(to: CGPoint(x: 7.5, y: 14.6), control: CGPoint(x: 9.4, y: 15.6))
        path.addLine(to: CGPoint(x: 7.3, y: 11))
        path.closeSubpath()
        return path
    }()

    private static let quadLeft: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 7.4, y: 27.6))
        path.addLine(to: CGPoint(x: 11.6, y: 27.6))
        path.addLine(to: CGPoint(x: 11.6, y: 38))
        path.addQuadCurve(to: CGPoint(x: 8, y: 38), control: CGPoint(x: 9.8, y: 38.9))
        path.closeSubpath()
        return path
    }()

    private static let latLeft: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 7.6, y: 14.2))
        path.addLine(to: CGPoint(x: 11.4, y: 14.2))
        path.addLine(to: CGPoint(x: 11.4, y: 20))
        path.addQuadCurve(to: CGPoint(x: 8, y: 18.2), control: CGPoint(x: 8.8, y: 19.8))
        path.closeSubpath()
        return path
    }()

    private static let gluteLeft: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 7.7, y: 24.8))
        path.addLine(to: CGPoint(x: 11.7, y: 24.8))
        path.addLine(to: CGPoint(x: 11.7, y: 30))
        path.addQuadCurve(to: CGPoint(x: 7.5, y: 29.4), control: CGPoint(x: 9.2, y: 30.6))
        path.closeSubpath()
        return path
    }()

    private static let hamstringLeft: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 7.6, y: 30.8))
        path.addLine(to: CGPoint(x: 11.6, y: 30.8))
        path.addLine(to: CGPoint(x: 11.6, y: 38.2))
        path.addQuadCurve(to: CGPoint(x: 8, y: 38.2), control: CGPoint(x: 9.8, y: 38.9))
        path.closeSubpath()
        return path
    }()

    /// Linke Form plus Spiegelung an der Mittelachse (x = 12).
    private static func mirrored(_ left: Path) -> Path {
        var path = left
        path.addPath(left.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 24, ty: 0)))
        return path
    }

    /// Abgerundetes Rechteck links plus Spiegelung.
    private static func pair(_ rect: CGRect, radius: CGFloat) -> Path {
        mirrored(Path(roundedRect: rect, cornerRadius: radius))
    }
}

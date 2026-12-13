import CoreGraphics
import Foundation

/// Zoom und Ausschnitt der Kamera am 3D-Körper: Zwei Finger zoomen (und verschieben dabei den Ausschnitt),
/// ein Finger dreht immer, auch gezoomt. Reine Rechnung ohne SceneKit, damit sie sich testen lässt.
///
/// `offset` ist die seitliche Verschiebung der Kamera in Metern (x nach rechts, y nach oben),
/// Punkte (`CGPoint`) kommen aus der Ansicht: Ursprung in der Mitte, y nach unten.
struct BodyZoom: Equatable {
    static let maxScale: CGFloat = 4
    /// Seitenverhältnis der Ansicht (Breite : Höhe), wie `MuscleBodyView` es festlegt.
    static let aspectRatio: CGFloat = 0.5

    private(set) var scale: CGFloat = 1
    private(set) var offset = CGPoint.zero

    /// Halbe sichtbare Höhe ohne Zoom, in Metern.
    private let baseHalfHeight: CGFloat
    private let baseFieldOfView: CGFloat

    init(fieldOfView: CGFloat, distance: CGFloat) {
        baseFieldOfView = fieldOfView
        baseHalfHeight = distance * tan(fieldOfView / 2 * .pi / 180)
    }

    var isZoomed: Bool { scale > 1.01 }

    /// Sichtfeld der Kamera in Grad: gleicher Abstand, engerer Blick.
    var fieldOfView: CGFloat {
        2 * atan(tan(baseFieldOfView / 2 * .pi / 180) / scale) * 180 / .pi
    }

    /// Meter je Punkt bei der aktuellen Vergrößerung.
    private func metersPerPoint(scale: CGFloat, viewHeight: CGFloat) -> CGFloat {
        guard viewHeight > 0 else { return 0 }
        return 2 * baseHalfHeight / scale / viewHeight
    }

    /// Zoomt um `factor`; die Stelle unter den Fingern (`anchor`, relativ zur Mitte) bleibt stehen.
    mutating func zoom(by factor: CGFloat, around anchor: CGPoint, viewHeight: CGFloat) {
        let newScale = min(max(scale * factor, 1), Self.maxScale)
        let before = metersPerPoint(scale: scale, viewHeight: viewHeight)
        let after = metersPerPoint(scale: newScale, viewHeight: viewHeight)
        scale = newScale
        offset.x += anchor.x * (before - after)
        offset.y -= anchor.y * (before - after)
        clamp()
    }

    /// Verschiebt den Ausschnitt mit dem Finger: der Körper folgt der Bewegung.
    mutating func pan(by translation: CGPoint, viewHeight: CGFloat) {
        let meters = metersPerPoint(scale: scale, viewHeight: viewHeight)
        offset.x -= translation.x * meters
        offset.y += translation.y * meters
        clamp()
    }

    mutating func reset() {
        scale = 1
        offset = .zero
    }

    /// Der Ausschnitt bleibt innerhalb des ungezoomten Bilds.
    private mutating func clamp() {
        let free = 1 - 1 / scale
        let maxY = baseHalfHeight * free
        let maxX = baseHalfHeight * Self.aspectRatio * free
        offset.x = min(max(offset.x, -maxX), maxX)
        offset.y = min(max(offset.y, -maxY), maxY)
    }
}

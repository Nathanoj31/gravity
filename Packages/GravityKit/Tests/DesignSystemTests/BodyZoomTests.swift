import CoreGraphics
@testable import DesignSystem
import Testing

struct BodyZoomTests {
    private let viewHeight: CGFloat = 400

    private func makeZoom() -> BodyZoom {
        BodyZoom(fieldOfView: 22, distance: 4.9)
    }

    @Test func startsUnzoomedWithBaseFieldOfView() {
        let zoom = makeZoom()
        #expect(!zoom.isZoomed)
        #expect(abs(zoom.fieldOfView - 22) < 0.001)
    }

    @Test func zoomNarrowsFieldOfViewAndStopsAtLimits() {
        var zoom = makeZoom()
        zoom.zoom(by: 2, around: .zero, viewHeight: viewHeight)
        #expect(zoom.isZoomed)
        #expect(zoom.fieldOfView < 12)
        zoom.zoom(by: 10, around: .zero, viewHeight: viewHeight)
        #expect(zoom.scale == BodyZoom.maxScale)
        zoom.zoom(by: 0.01, around: .zero, viewHeight: viewHeight)
        #expect(zoom.scale == 1)
        #expect(zoom.offset == .zero)
    }

    @Test func zoomKeepsPointUnderFingers() {
        var zoom = makeZoom()
        // Oberhalb der Mitte (y nach unten negativ) zoomen: die Kamera wandert nach oben.
        zoom.zoom(by: 2, around: CGPoint(x: 0, y: -100), viewHeight: viewHeight)
        #expect(zoom.offset.y > 0)
        #expect(zoom.offset.x == 0)
    }

    @Test func panMovesOnlyWhileZoomedAndStaysInside() {
        var zoom = makeZoom()
        zoom.pan(by: CGPoint(x: 50, y: 50), viewHeight: viewHeight)
        #expect(zoom.offset == .zero)
        zoom.zoom(by: 3, around: .zero, viewHeight: viewHeight)
        zoom.pan(by: CGPoint(x: 0, y: 10_000), viewHeight: viewHeight)
        let limit = zoom.offset.y
        zoom.pan(by: CGPoint(x: 0, y: 10_000), viewHeight: viewHeight)
        #expect(zoom.offset.y == limit)
        #expect(limit > 0)
        zoom.reset()
        #expect(!zoom.isZoomed)
    }
}

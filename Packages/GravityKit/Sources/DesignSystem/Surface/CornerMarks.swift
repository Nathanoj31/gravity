import SwiftUI

/// Zwei Eckmarken (oben links, unten rechts) als Rahmen jeder Fläche (gewählt 13.12.2026, Runde 4, 4C).
struct CornerMarks: Shape {
    var length: CGFloat = 20
    var radius: CGFloat = 6

    /// Strichstärke; die Marken liegen ganz innerhalb der Fläche, damit ein `clipShape` sie nicht anschneidet.
    var lineWidth: CGFloat = 1.5

    func path(in fullRect: CGRect) -> Path {
        let rect = fullRect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        var path = Path()
        // Oben links
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        // Unten rechts
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        return path
    }
}

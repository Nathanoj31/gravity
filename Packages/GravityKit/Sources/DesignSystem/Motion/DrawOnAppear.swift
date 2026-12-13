import SwiftUI

/// Zeichnet ein Diagramm beim ersten Erscheinen von links nach rechts ein (Runde 5, Wahl 11B vom 13.12.2026).
/// Bei „Bewegung reduzieren“ steht es sofort da.
struct DrawOnAppear: ViewModifier {
    var duration: Double = 0.9

    @State private var progress: CGFloat = 0
    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) {
                GeometryReader { proxy in
                    // Etwas breiter als die Ansicht, damit Endpunkt und Schein am Ende ganz sichtbar sind.
                    Rectangle()
                        .frame(width: (proxy.size.width + 40) * progress)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, -40)
                        .offset(x: -20)
                }
            }
            .onAppear {
                guard !hasAppeared else { return }
                hasAppeared = true
                if reduceMotion {
                    progress = 1
                } else {
                    withAnimation(.easeOut(duration: duration)) { progress = 1 }
                }
            }
    }
}

public extension View {
    /// Lässt Linien und Balken beim ersten Erscheinen von links nach rechts einlaufen.
    func drawOnAppear(duration: Double = 0.9) -> some View {
        modifier(DrawOnAppear(duration: duration))
    }
}

import SwiftUI

/// Ruhiger Sternenhimmel als Seitenhintergrund (Weltraum-Look, zuerst im Skill-Baum).
/// Die Sterne liegen fest (gleicher Startwert), damit nichts beim Scrollen oder Neuzeichnen flackert.
public struct StarField: View {
    private let count: Int
    private let seed: UInt64

    /// - Parameters:
    ///   - count: Anzahl der Sterne auf der ganzen Fläche.
    ///   - seed: Startwert der Verteilung; gleicher Wert = gleicher Himmel.
    public init(count: Int = 140, seed: UInt64 = 42) {
        self.count = count
        self.seed = seed
    }

    public var body: some View {
        Canvas { context, size in
            var generator = SeededGenerator(seed: seed)
            for _ in 0..<count {
                let x = Double.random(in: 0...1, using: &generator) * size.width
                let y = Double.random(in: 0...1, using: &generator) * size.height
                let radius = Double.random(in: 0.4...1.4, using: &generator)
                let opacity = Double.random(in: 0.15...0.6, using: &generator)
                let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
            }
        }
        .accessibilityHidden(true)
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

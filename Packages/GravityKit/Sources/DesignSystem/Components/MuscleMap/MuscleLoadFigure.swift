import Domain
import SwiftUI

/// Ganze Mini-Figur von vorn und hinten nebeneinander, Muskeln nach Belastung eingefärbt:
/// der stärkste Muskel voll in der Farbe, schwächere blasser, unbelastete neutral.
/// Gleiche Formen wie die Muskelkarte der Übungs-Vorschaubilder (`MuscleMapFigure`).
public struct MuscleLoadFigure: View {
    private let load: [MuscleGroup: Double]
    private let color: Color
    private let height: CGFloat

    /// - Parameters:
    ///   - load: Belastung je Muskel, z. B. gewichtete Sätze eines Trainings.
    ///   - height: Höhe einer Figur; die Breite ergibt sich aus dem Seitenverhältnis 1 : 2.
    public init(load: [MuscleGroup: Double], color: Color = GravityColor.Data.strength, height: CGFloat = 110) {
        self.load = load
        self.color = color
        self.height = height
    }

    public var body: some View {
        HStack(spacing: height * 0.08) {
            figure(.front)
            figure(.back)
        }
        .accessibilityHidden(true)
    }

    private func figure(_ side: MuscleMapFigure.Side) -> some View {
        let maximum = load.values.max() ?? 0
        let load = load
        let color = color
        return Canvas { context, size in
            let scale = size.height / 48
            context.scaleBy(x: scale, y: scale)
            for part in MuscleMapFigure.parts(side) {
                let value = part.muscles.map { load[$0] ?? 0 }.max() ?? 0
                let fill: Color = maximum > 0 && value > 0
                    ? color.opacity(0.3 + 0.7 * value / maximum)
                    : .white.opacity(0.16)
                context.fill(part.path, with: .color(fill))
            }
        }
        .frame(width: height / 2, height: height)
    }
}

#Preview {
    MuscleLoadFigure(load: [.lats: 8, .upperBack: 6, .biceps: 4, .rearDelts: 2, .forearms: 1])
        .padding()
        .background(GravityColor.background)
}

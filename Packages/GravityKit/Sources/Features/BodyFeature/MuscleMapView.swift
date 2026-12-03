import DesignSystem
import Domain
import SwiftUI

/// Vereinfachtes Körpermodell von vorne oder hinten; jede Muskelgruppe bekommt eine Farbe (BO-03, BO-04).
///
/// Die Formen liegen in einem Raster von 100 × 220 Punkten und werden auf die verfügbare Größe skaliert.
struct MuscleMapView: View {
    enum Side: String, CaseIterable, Identifiable {
        case front
        case back

        var id: Self { self }

        var title: String {
            switch self {
            case .front: "Vorne"
            case .back: "Hinten"
            }
        }
    }

    let side: Side
    let color: (MuscleGroup) -> Color

    private static let gridSize = CGSize(width: 100, height: 220)

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / Self.gridSize.width, proxy.size.height / Self.gridSize.height)
            let offset = CGPoint(
                x: (proxy.size.width - Self.gridSize.width * scale) / 2,
                y: (proxy.size.height - Self.gridSize.height * scale) / 2
            )
            ZStack(alignment: .topLeading) {
                ForEach(Array(Self.silhouette.enumerated()), id: \.offset) { _, part in
                    shape(part, scale: scale, offset: offset, fill: GravityColor.surfaceElevated)
                }
                ForEach(Array(Self.regions(for: side).enumerated()), id: \.offset) { _, region in
                    shape(region.part, scale: scale, offset: offset, fill: color(region.muscle))
                }
            }
        }
        .aspectRatio(Self.gridSize.width / Self.gridSize.height, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func shape(_ part: BodyPart, scale: CGFloat, offset: CGPoint, fill: Color) -> some View {
        RoundedRectangle(cornerRadius: min(part.rect.width, part.rect.height) * scale * part.roundness, style: .continuous)
            .fill(fill)
            .frame(width: part.rect.width * scale, height: part.rect.height * scale)
            .position(x: offset.x + part.rect.midX * scale, y: offset.y + part.rect.midY * scale)
    }
}

// MARK: - Formen

private struct BodyPart {
    let rect: CGRect
    /// 0,5 = Kapsel, kleiner = eckiger.
    let roundness: CGFloat

    init(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, roundness: CGFloat = 0.5) {
        rect = CGRect(x: x, y: y, width: width, height: height)
        self.roundness = roundness
    }

    /// Spiegelbild an der Körpermitte (x = 50).
    var mirrored: BodyPart {
        BodyPart(100 - rect.maxX, rect.minY, rect.width, rect.height, roundness: roundness)
    }
}

private struct MuscleRegion {
    let muscle: MuscleGroup
    let part: BodyPart
}

private extension MuscleMapView {
    static let silhouette: [BodyPart] = [
        BodyPart(39, 2, 22, 24),
        BodyPart(44, 22, 12, 10, roundness: 0.3),
        BodyPart(28, 28, 44, 70, roundness: 0.3),
        BodyPart(16, 32, 14, 70),
        BodyPart(16, 32, 14, 70).mirrored,
        BodyPart(30, 92, 19, 122, roundness: 0.4),
        BodyPart(30, 92, 19, 122, roundness: 0.4).mirrored,
    ]

    /// Linke Körperhälfte; die rechte entsteht durch Spiegeln.
    static func regions(for side: Side) -> [MuscleRegion] {
        let left: [MuscleRegion]
        switch side {
        case .front:
            left = [
                MuscleRegion(muscle: .sideDelts, part: BodyPart(20, 32, 9, 15)),
                MuscleRegion(muscle: .frontDelts, part: BodyPart(27, 31, 11, 13)),
                MuscleRegion(muscle: .chest, part: BodyPart(33, 39, 16, 17, roundness: 0.35)),
                MuscleRegion(muscle: .biceps, part: BodyPart(18, 49, 10, 21)),
                MuscleRegion(muscle: .forearms, part: BodyPart(17, 72, 10, 26)),
                MuscleRegion(muscle: .abs, part: BodyPart(40, 58, 9.5, 34, roundness: 0.3)),
                MuscleRegion(muscle: .abductors, part: BodyPart(29, 92, 7, 18)),
                MuscleRegion(muscle: .quads, part: BodyPart(32, 108, 13, 46)),
                MuscleRegion(muscle: .adductors, part: BodyPart(44.5, 104, 5, 28)),
                MuscleRegion(muscle: .calves, part: BodyPart(33, 162, 10, 34)),
            ]
        case .back:
            left = [
                MuscleRegion(muscle: .upperBack, part: BodyPart(37, 25, 13, 24, roundness: 0.35)),
                MuscleRegion(muscle: .sideDelts, part: BodyPart(20, 32, 9, 15)),
                MuscleRegion(muscle: .rearDelts, part: BodyPart(27, 32, 11, 12)),
                MuscleRegion(muscle: .lats, part: BodyPart(31, 50, 15, 28, roundness: 0.35)),
                MuscleRegion(muscle: .triceps, part: BodyPart(18, 49, 10, 21)),
                MuscleRegion(muscle: .forearms, part: BodyPart(17, 72, 10, 26)),
                MuscleRegion(muscle: .lowerBack, part: BodyPart(42, 76, 8, 16, roundness: 0.3)),
                MuscleRegion(muscle: .glutes, part: BodyPart(32, 93, 17, 20, roundness: 0.45)),
                MuscleRegion(muscle: .hamstrings, part: BodyPart(32, 115, 14, 42)),
                MuscleRegion(muscle: .calves, part: BodyPart(32, 160, 12, 34)),
            ]
        }
        return left + left.map { MuscleRegion(muscle: $0.muscle, part: $0.part.mirrored) }
    }
}

#Preview {
    HStack {
        MuscleMapView(side: .front) { GravityColor.recovery(percent: $0 == .chest ? 20 : 90) }
        MuscleMapView(side: .back) { GravityColor.recovery(percent: $0 == .lats ? 50 : 90) }
    }
    .frame(height: 300)
    .padding()
    .background(GravityColor.surface)
    .gravityTheme()
}

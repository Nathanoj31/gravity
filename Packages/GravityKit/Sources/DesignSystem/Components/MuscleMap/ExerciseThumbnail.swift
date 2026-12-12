import Domain
import SwiftUI

/// Vorschaubild einer Übung („Muskelkarte“): Ausschnitt einer Mini-Figur, auf der die trainierten
/// Muskeln hervorgehoben sind. Hauptmuskeln kräftig, Nebenmuskeln blass, Rest neutral.
/// Die Ansicht (vorn/hinten) und der Ausschnitt (Ober-, Rumpf-, Unterkörper) folgen den Muskeln.
/// Cardio-Übungen zeigen stattdessen ein Lauf-Symbol in der Cardio-Farbe.
public struct ExerciseThumbnail: View {
    private let primary: Set<MuscleGroup>
    private let secondary: Set<MuscleGroup>
    private let isCardio: Bool
    private let size: CGFloat

    public init(
        primary: Set<MuscleGroup>,
        secondary: Set<MuscleGroup> = [],
        kind: ExerciseKind,
        size: CGFloat = 48
    ) {
        self.primary = primary
        self.secondary = secondary.subtracting(primary)
        // Cardio mit Muskelangabe (z. B. Rudergerät) bleibt trotzdem ein Cardio-Bild.
        isCardio = kind == .cardio
        self.size = size
    }

    public var body: some View {
        content
            .frame(width: size, height: size)
            .background(
                GravityColor.surfaceElevated,
                in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            )
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        if isCardio {
            Image(systemName: "figure.run")
                .font(.gravity(size: size * 0.42, weight: .semibold))
                .foregroundStyle(GravityColor.Data.cardio)
        } else {
            figure
        }
    }

    private var figure: some View {
        let side = MuscleMapLayout.side(primary: primary, secondary: secondary)
        let origin = MuscleMapFigure.cropOrigin(for: MuscleMapLayout.region(primary: primary, secondary: secondary))
        let primary = primary
        let secondary = secondary
        return Canvas { context, canvasSize in
            let scale = canvasSize.width / MuscleMapFigure.cropSize
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -origin.x, y: -origin.y)
            for part in MuscleMapFigure.parts(side) {
                context.fill(part.path, with: .color(Self.color(for: part, primary: primary, secondary: secondary)))
            }
        }
        .frame(width: size * 0.92, height: size * 0.92)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
    }

    private static func color(for part: MuscleMapFigure.Part, primary: Set<MuscleGroup>, secondary: Set<MuscleGroup>) -> Color {
        if !part.muscles.isDisjoint(with: primary) { return GravityColor.Data.strength }
        if !part.muscles.isDisjoint(with: secondary) { return GravityColor.Data.strength.opacity(0.38) }
        return .white.opacity(0.16)
    }
}

/// Wählt Ansicht und Ausschnitt der Muskelkarte. Hauptmuskeln zählen doppelt.
enum MuscleMapLayout {
    private static let backMuscles: Set<MuscleGroup> = [
        .rearDelts, .upperBack, .lats, .lowerBack, .triceps, .glutes, .hamstrings, .abductors,
    ]

    static func side(primary: Set<MuscleGroup>, secondary: Set<MuscleGroup>) -> MuscleMapFigure.Side {
        let back = weight(primary, secondary) { backMuscles.contains($0) }
        let front = weight(primary, secondary) { !backMuscles.contains($0) && $0 != .forearms && $0 != .calves }
        return back > front ? .back : .front
    }

    static func region(primary: Set<MuscleGroup>, secondary: Set<MuscleGroup>) -> BodyRegion? {
        let regions = BodyRegion.allCases.map { region in
            (region, weight(primary, secondary) { $0.region == region })
        }
        guard let best = regions.max(by: { $0.1 < $1.1 }), best.1 > 0 else { return nil }
        // Bei Gleichstand gewinnt die zuerst genannte Region (Oberkörper vor Rumpf vor Beinen).
        return regions.first { $0.1 == best.1 }?.0
    }

    private static func weight(
        _ primary: Set<MuscleGroup>,
        _ secondary: Set<MuscleGroup>,
        where matches: (MuscleGroup) -> Bool
    ) -> Int {
        primary.filter(matches).count * 2 + secondary.filter(matches).count
    }
}

#Preview {
    VStack(spacing: GravitySpacing.small) {
        HStack {
            ExerciseThumbnail(primary: [.chest], secondary: [.frontDelts, .triceps], kind: .weightReps)
            ExerciseThumbnail(primary: [.lats], secondary: [.biceps, .upperBack], kind: .weightReps)
            ExerciseThumbnail(primary: [.sideDelts], kind: .weightReps)
            ExerciseThumbnail(primary: [.biceps], secondary: [.forearms], kind: .weightReps)
        }
        HStack {
            ExerciseThumbnail(primary: [.abs], kind: .bodyweight)
            ExerciseThumbnail(primary: [.hamstrings], kind: .weightReps)
            ExerciseThumbnail(primary: [.quads, .glutes], secondary: [.hamstrings], kind: .weightReps)
            ExerciseThumbnail(primary: [.calves], kind: .weightReps)
        }
        HStack {
            ExerciseThumbnail(primary: [], kind: .weightReps)
            ExerciseThumbnail(primary: [.upperBack], kind: .cardio)
        }
    }
    .padding()
    .background(GravityColor.surface)
}

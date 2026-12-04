import Domain
import SwiftUI

/// Vorschaubild einer Übung: Symbol des Geräts auf einer Fläche in der Farbe der Körperregion.
/// Ersetzt Fotos, solange es keine Übungsbilder gibt.
public struct ExerciseThumbnail: View {
    private let systemImage: String
    private let color: Color
    private let size: CGFloat

    public init(equipment: Equipment, kind: ExerciseKind, region: BodyRegion?, size: CGFloat = 48) {
        systemImage = kind == .cardio ? "figure.run" : equipment.symbolName
        color = kind == .cardio ? GravityColor.cardio : (region?.tint ?? GravityColor.textSecondary)
        self.size = size
    }

    public var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(color.opacity(0.14))
                    .overlay {
                        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                            .strokeBorder(color.opacity(0.18), lineWidth: 1)
                    }
            }
            .accessibilityHidden(true)
    }
}

public extension Equipment {
    /// SF Symbol für Vorschaubilder und Listen.
    var symbolName: String {
        switch self {
        case .barbell: "figure.strengthtraining.traditional"
        case .dumbbell: "dumbbell.fill"
        case .cable: "point.topleft.down.to.point.bottomright.curvepath.fill"
        case .machine: "gearshape.2.fill"
        case .plateLoaded: "circle.circle.fill"
        case .kettlebell: "scalemass.fill"
        case .band: "lasso"
        case .bodyweight: "figure.core.training"
        case .cardioMachine: "figure.run"
        case .other: "figure.mixed.cardio"
        }
    }
}

public extension BodyRegion {
    /// Farbe der Körperregion in Vorschaubildern.
    var tint: Color {
        switch self {
        case .upperBody: GravityColor.strength
        case .core: GravityColor.warning
        case .lowerBody: GravityColor.body
        }
    }
}

#Preview {
    HStack {
        ExerciseThumbnail(equipment: .barbell, kind: .weightReps, region: .upperBody)
        ExerciseThumbnail(equipment: .cable, kind: .weightReps, region: .lowerBody)
        ExerciseThumbnail(equipment: .bodyweight, kind: .bodyweight, region: .core)
        ExerciseThumbnail(equipment: .cardioMachine, kind: .cardio, region: nil)
    }
    .padding()
    .background(GravityColor.surface)
}

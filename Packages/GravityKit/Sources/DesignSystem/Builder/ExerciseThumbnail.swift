import Domain
import SwiftUI

/// Kleines Vorschaubild einer Übung: Symbol des Geräts auf einer abgerundeten Fläche.
/// Ersetzt Übungsbilder, solange Gravity keine eigenen Illustrationen mitbringt.
public struct ExerciseThumbnail: View {
    private let equipment: Equipment
    private let size: CGFloat

    public init(_ equipment: Equipment, size: CGFloat = 48) {
        self.equipment = equipment
        self.size = size
    }

    public var body: some View {
        Image(systemName: equipment.symbolName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(equipment.tint)
            .frame(width: size, height: size)
            .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

public extension Equipment {
    /// SF Symbol für Listen und Karten.
    var symbolName: String {
        switch self {
        case .barbell: "figure.strengthtraining.traditional"
        case .dumbbell: "dumbbell.fill"
        case .cable: "point.topleft.down.to.point.bottomright.curvepath.fill"
        case .machine: "gearshape.2.fill"
        case .plateLoaded: "circle.circle.fill"
        case .kettlebell: "scalemass.fill"
        case .band: "bandage.fill"
        case .bodyweight: "figure.core.training"
        case .cardioMachine: "figure.run"
        case .other: "square.grid.2x2.fill"
        }
    }

    /// Dezente Farbe je Gerätegruppe, damit die Liste nicht einfarbig wirkt.
    var tint: Color {
        switch self {
        case .barbell, .plateLoaded: GravityColor.strength
        case .dumbbell, .kettlebell: GravityColor.highlight
        case .cable, .band: GravityColor.occupancy
        case .machine: GravityColor.body
        case .bodyweight: GravityColor.recovery
        case .cardioMachine: GravityColor.cardio
        case .other: GravityColor.textSecondary
        }
    }
}

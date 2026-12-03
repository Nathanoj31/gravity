import DesignSystem
import SwiftUI

/// Aktionen aus dem Training-Tab, die andere Bereiche betreffen. Der AppRouter setzt sie um.
public enum TrainingAction: Hashable, Sendable {
    case startFreeWorkout
    case resumeWorkout
    case addPastWorkout
    case openExercises
}

/// Training-Tab: Training starten oder fortsetzen, nachtragen, Übungen (requirements.md, Abschnitt 2.2).
///
/// Stand M1: freies Training und Übungen. Pläne, Splits, Mesozyklen und Vorlagen folgen in M3.
public struct TrainingView: View {
    private let hasActiveWorkout: Bool
    private let onAction: @MainActor (TrainingAction) -> Void

    public init(hasActiveWorkout: Bool, onAction: @escaping @MainActor (TrainingAction) -> Void) {
        self.hasActiveWorkout = hasActiveWorkout
        self.onAction = onAction
    }

    public var body: some View {
        GravityScreen("Training") {
            TileGrid {
                if hasActiveWorkout {
                    tile("Training fortsetzen", systemImage: "play.fill", color: GravityColor.accentDefault, action: .resumeWorkout)
                } else {
                    tile("Freies Training", systemImage: "bolt.fill", color: GravityColor.accentDefault, action: .startFreeWorkout)
                }
                tile("Nachtragen", systemImage: "clock.arrow.circlepath", color: GravityColor.cardio, action: .addPastWorkout)
                tile("Übungen", systemImage: "list.bullet", color: GravityColor.strength, action: .openExercises)
            }

            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                SectionHeader("Pläne")
                ContentUnavailableView(
                    "Noch keine Pläne",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Pläne, Splits und Vorlagen kommen mit dem nächsten Ausbau.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, GravitySpacing.medium)
                .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            }
        }
    }

    private func tile(_ title: String, systemImage: String, color: Color, action: TrainingAction) -> some View {
        Button {
            onAction(action)
        } label: {
            QuickAccessTile(title, systemImage: systemImage, color: color)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        TrainingView(hasActiveWorkout: false) { _ in }
    }
    .gravityTheme()
}
